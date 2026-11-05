# Own markdown fence and section scanning - Implementation Execution
**Task**: 266 (feature)

## Task Reference
- **Task ID**: internal-266
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/266-own-markdown-fence-and-section-scanning
- **Template Version**: 2.2
- **Review Anchor**: fbdc657b197bf4d949ca8ad1e38b58d3f82f843a
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Execute the implementation following the plan in d-implementation-plan.md and e-testing-plan.md.

## Execution Checklist
- [x] Read d-implementation-plan.md and e-testing-plan.md thoroughly
- [x] Verify all prerequisites met
- [x] Execute implementation steps sequentially
- [x] Update "Actual Results" for each step
- [x] Document any deviations from plan

## Actual Results

All fourteen steps executed. Three commits, each green and each carrying its own
`script-hashes.json` refresh, so no intermediate commit reports a sha256
mismatch.

### Step 1: Baseline, fixtures, and the failing test
- **Planned**: NFR1 "before" median while the tree still is the baseline;
  `create_fence_fixtures`; the decoy test, run and watched to fail.
- **Actual**: Done. `evidence/nfr1.md` records median **and spread** for
  both commands (`cwf-manage validate` 0.798 s, spread 0.115).
  `create_fence_fixtures($dir)` added to `t/lib/CWFTest/Fixtures.pm` with 14
  categories, `@EXPORT_OK`, and the module header list refreshed (it was one
  behind — `create_templates_tree` was unlisted).
- **The decoy fixture had to be rebuilt, and that is the useful result.** The
  first version **passed against the unfixed code**. Its nested block contained
  an **even** number of fence-shaped lines before the decoy status, so the naive
  `/^```/` toggle's parity came out accidentally correct and the test proved
  nothing. Rewritten with an odd count; `extract_field` then returned `Decoy` as
  required, and the fixture carries that reasoning as a comment so the next
  author does not reintroduce the accident.

### Step 2-3: `fence_map` and `fence_unclosed`
- **Actual**: Body **moved** from `SectionRefs::_blank_fenced_lines`, not
  retyped. All four pushes converted (three `''` → 1, one `$line` → 0); closers
  amended to `[ \t]*\R?\z`; `wantarray` with void context taking the scalar arm;
  the ASCII-only invariant commented as the load-bearing property and `/a` as its
  guard. `fence_unclosed` opens `<:raw`, checks the read as well as the open,
  normalises with `s/\x0D\x0A?/\n/g` (**not** `\R`), and returns
  `wantarray ? (undef, "$!") : undef` for the unreadable case.
- **Deviations**: none.

### Step 4-6: `SectionRefs`, `MarkdownParser`, `Backlog`
- **Actual**: `_blank_fenced_lines` keeps its name, argument and
  `($lines, $unclosed)` return, and becomes split → `fence_map` → blank-or-keep;
  its `split /\n/, -1` became `split /^/` and nothing depended on the trailing
  phantom field. `_slurp`'s `:encoding(UTF-8)` untouched. `section_bounds` and
  `find_field_line_lines` added; `has_section` and `find_field_line` became
  compositions over them. `Backlog::_build_fence_map` deleted and its three call
  sites repointed, with `scalar` at `:532` so the two return branches keep the
  same arity.
- **Deviation, recorded**: `status_set` could not call `find_field_line_lines`
  directly, because `$STATUS_SECTION_RE` and `$STATUS_KEY_RE` are file-scope
  `my` variables declared **below** it (they sit beside `_find_status_line` at
  the bottom of the module). Rather than lift two lexicals over 700 lines of
  code, `_find_status_line` gained a lines-taking sibling
  `_find_status_line_lines` — the same from_file/from_lines pairing this task
  introduces one layer down, and it keeps the regexes private where they are.

### Step 7-8: `TaskState`
- **Actual**: Six loops converged; `_collect_review_states` uses **one**
  whole-file map for all three of its loops, with the semantic change (the two
  sub-range loops now inherit parity instead of resetting it) argued in place
  rather than asserted to be null. `review_complete` gained the unclosed guard.
  Both writers route through `_read_normalised_for_write` /
  `_write_normalised`, and `_task_reference_set`'s second read at `:758` is
  gone — that branch is the **first-time** set, i.e. the common path, and it
  discarded the normalised lines.
- **Behaviour change, deliberate**: `cwf-set-status` on a missing file now
  reports `Cannot stat …` (class 6) where it reported `No **Status**: field
  found` (class 2). `t/cwf-set-status.t:106` pinned the old string; **the pin
  was the thing that was wrong** — it asserted that a file which could not be
  opened is a file with no status field. Updated, with the old assertion
  inverted into an `unlike` so the conflation cannot come back.
- **Deviation, recorded**: `_read_normalised_for_write` returns **three**
  values, not the two the plan's sketch shows: `(\@lines, $mode, $normalised)`.
  The plan's `_already_lf($file_path)` in the D15b early return would have been
  a second read of a file the sub has just read — exactly what the same step
  deletes at `:758`. The third value carries the answer instead.

### Step 9-11: line model, base-path ladder, `.gitattributes`, conventions
- **Actual**: All five conversions done **with their reassemblies**
  (`PerlConventions` needed `join ''` *and* the `$ln = "\n"` sentinel;
  `backlog-manager`'s `map` deletion restored the trailing-terminator property
  explicitly; `cwf-apply-artefacts` needed all three joins and the manual
  `.= "\n"` removed). The four command-output sites are confirmed unchanged.
  `base_path_checked` hosted in `CWF::Versioning`, `doc_pathspec` repointed, the
  message split so each caller supplies its own consequence clause.
  `.gitattributes` added to **both** mirrored allowlists. `<base-path>` is a
  manifest **token**, substituted before dispatch so `apply_line_additive`'s
  `[\r\n]` guard covers it, and a rejected value **drops the row**.
  `docs/conventions/perl.md` gained the line-model rule and its discriminator;
  `PerlConventions` gained the `line_model` row (with `%LINE_MODEL_EXEMPT`) and
  the `Pod::Checker` row.
- **Deviation, recorded**: `base_path_checked($prefix, $consequence, $cfg)` takes
  the caller's consequence clause and emits the joined line itself, rather than
  emitting a generic half for the caller to append to. A caller appending to a
  returned half would have to remember the terminating newline — `warn` on an
  unterminated string appends `at FILE line N.` — so "exactly one line,
  terminated" is structural this way and a convention the other way.
- **Deviation, recorded**: `t/security-review-changeset.t` TC23 asserted the
  helper's only `CWF::Versioning::` symbol is `read_config`. It now also calls
  `base_path_checked`. The invariant TC23 protects — one resolved config path,
  no overlay merge — is unchanged, and the test now asserts that positively: the
  allowed set is both symbols, **plus** a new assertion that `base_path_checked`
  reads through `read_config`. Widening the set without that second assertion
  would have hollowed the case out.

### Step 12: The comparison run
- **Actual**: `evidence/compare-run.pl` + `compare-capture.pl`, both committed.
  Guard triad (fresh `mkdir` must succeed, `lstat`, `! -l`, no group/other bits);
  `git archive` + `tar -xf -C <extract>`; working tree asserted unchanged across
  the extraction; negative control on `$INC{'CWF/MarkdownParser.pm'}`'s sha256.
  **24,561 comparison points, 0 deltas, negative control OK.** Full result in
  `evidence/README.md`, which carries the method, the result and the
  adjudication in one file.
- **Deviation, recorded**: the archive is `-- .cwf` rather than
  `-- .cwf/lib .cwf/scripts`. The apply-artefacts axis has to give each pass its
  **own** manifest: handed the live one, the baseline helper exits 3 because
  `.gitattributes` is not in its allowlist, and never writes `CLAUDE.md` at all.
- **Deviation, recorded**: the two full captures (~24.5k lines of digests each)
  are **not** committed — the summary, the control block, the delta count and
  the driver are. They are not human-reviewable and the committed driver
  regenerates them deterministically in a few seconds.
- **Three capture defects were found and fixed, and each had produced a
  *passing* axis that measured nothing** — the exact shape this gate exists to
  refuse:
  1. `cwf-apply-artefacts` aborts at the `CLAUDE.md` conflict prompt with no
     tty, so the digest was of a file nothing wrote — equal across both passes
     for the worst possible reason. Fixed with `CWF_UPGRADE_RESOLVE=new`.
  2. `PerlConventions` and `TemplateRefs` report **nothing** on a clean tree, so
     their axes were empty. Both now also run over planted trees. The
     `PerlConventions` fixture includes the **glue case** — a comment whose last
     word is `get_workflow` directly above a line starting `_files($x);` — which
     is what makes the sentinel-plus-rejoin half of the conversion demonstrated
     rather than assumed.
  3. `TemplateRefs`' scan-failed detection was miswritten (`ref $v[0]` is false
     for a clean empty list), so a clean scan recorded as `scan-failed`.
- **Honest limitation, recorded**: the `backlog-manager add` axis is weak. Both
  the with- and without-final-newline bodies produce the same `BACKLOG.md`
  digest in both passes, so it cannot distinguish "the terminator was restored"
  from "the serialiser would have added one anyway". Said so in `README.md`
  rather than presented as proof of the mechanism.

### Step 13-14: Documentation, roster, manifest, validation
- **Actual**: `CWF::MarkdownParser` gained its first POD, one contiguous block
  after `__END__`, with `NAME` plus `DESCRIPTION`, `SUBROUTINES`, `DIAGNOSTICS`
  and `CONFIGURATION AND ENVIRONMENT`. `DIAGNOSTICS` does **not** cite
  `status_set` for the errno branch (Step 7 removed that call); it names
  `alignment-resolve` and notes the branch is reachable only through a TOCTOU
  race. `CWF::TaskState` gained a `DIAGNOSTICS` block listing all **six**
  `status_set` classes. The reader-reference doc's roster section was rewritten
  as **the** roster with **two axes** (fence rule, section scoping), and the
  prose that enumerated the fence rule a second time in that same file was
  folded into it. Three in-code annotations reduced to backticked
  `path.md#anchor` pointers.
- **Rename audit run** over all eleven names. `_build_fence_map` survives only
  in the roster row that records its deletion and in `Backlog.pm`'s comment
  saying the same. `gitattributes-entries` surfaced
  `.claude/skills/cwf-init/SKILL.md:71`, which the plan left as an explicit
  decision: **it gains a mention**, because that line names the sibling
  `gitignore-entries` artefact at the same install step and reads as a complete
  list when it is not.
- **Step 14**: `prove -r t/` **green** (98 files, 1739 tests).
  `cwf-manage validate` **OK**. `git grep 'split /\n/'` over `.cwf/` returns
  only the four exempt sites plus documentation and comments. `Pod::Checker`
  reports 0 errors on the new POD and none anywhere in the scan roots. NFR1
  "after" recorded in `evidence/nfr1.md`: `cwf-manage validate` 0.798 s →
  1.036 s (+30%), which is larger than either sample's spread and is therefore
  a real change, argued rather than gated.

### The write path double-encoded, and it corrupted this file before it was caught

**A defect this phase introduced, shipped into a real workflow file, and then
found.** Recorded in full because the way it was found is the point.

`_write_normalised` encodes unconditionally, on the plan's stated premise that
`@lines` "arrive from a plain open under `PERL5OPT=-CDSLA`, i.e. decoded
characters". **Measured: that premise is false inside this module.** The same
`open my $fh, '<', $path` yields `unix,perlio,utf8` and a decoded string when
called from a script, and yields **bytes** when called from
`CWF::TaskState::_read_normalised_for_write` — with `-CDSLA` set in both cases.
Paired with the encode, every non-ASCII character in a workflow file was written
double-encoded.

It fires **silently**. A byte string has no wide character, so nothing warns —
which is the same asymmetry the plan already records for the Latin-1 case, one
layer up: only codepoints above U+00FF raise `Wide character in print`, exactly
the wrong way round for noticing.

**How it surfaced**: `cwf-record-reviewers` writes the roster through
`reviewers_launched_set` → `_task_reference_set`, so recording this phase's own
reviewer roster rewrote *this file* and turned all 24 of its em dashes and
ellipses into `C3 A2 C2 80 C2 94`. It was visible only because the harness
echoed the changed lines back.

**Fix**: pin both ends. The read is now `<:raw` plus an explicit
`decode('UTF-8', …, FB_CROAK | LEAVE_SRC)`, so the pairing is symmetric by
construction rather than by ambient environment — the same reasoning
`SectionRefs::_slurp` already carries for its own layer pin, and `FB_CROAK`
rather than the substitution default because this is a write path and a U+FFFD
would be baked into the rewritten document. `t/fence-convergence.t` now carries
the regression, over three cases: an em dash, U+00B1 (the one that fails
silently) and a codepoint above U+00FF.

**The file was repaired** by reversing one round of double-encoding (decode
UTF-8, encode Latin-1), under assertions that refuse to run unless every decoded
codepoint is below U+0100 and the result is valid UTF-8. Running that detector
over all 2500 tracked `.md` files found exactly one other hit — a single em dash
in task 48's retrospective, dating from before the Task 59 rebrand (the line
still says `cig-`). BACKLOG'd rather than fixed: archived prose, breaks no
tooling.

**What this says about the plan.** The plan reasoned about the encode carefully
and got the direction right for the case it named. What it could not do from
prose is check which layers an `open` actually gets at that call site. The
lesson is the repo's own rule: for an empirical claim about tool behaviour,
measure rather than cite — and this defect is the cost of not having measured it
before writing the encode.

## Blockers Encountered

### The widening made twelve historical documents unparseable — found, diagnosed, repaired

Not a blocker in the end, but the largest thing this phase turned up, and it was
**outside the plan entirely**.

After the fence convergence landed, `cwf-manage validate` reported 12 `WORKFLOW`
violations that a stashed baseline did not: task documents from tasks 4-142
whose `**Status**` line had become unreachable.

**The rule is right and the documents are wrong.** Each carries an outer fence
quoting a document that itself contains a ` ```lang ` block. Under CommonMark the
inner block's closer closes the **outer** fence — a closing fence may be indented
up to three spaces and need only be as long as its opener — so the rest of the
file reads as fenced. `cwf-markdown-reader`, this repo's own parser, has always
agreed; only `CWF::MarkdownParser`'s naive toggle did not, and it was right here
by accident, having missed both indented delimiters.

This is exactly the class the plan marks blocking: *"any field-extraction delta
whose 'after' value is `Unknown` … a gate that waves through the one class it
cannot fix downstream is not a gate."* Left alone it would have silently dropped
twelve tasks' statuses into `StatusAggregator`'s warning-suppressed 0%.

**Repaired**, by lengthening the outer delimiters. The repair was mechanical
rather than by hand: intent is recoverable from the info string (a delimiter
carrying one is always an opener; a bare one closes the innermost open block),
and the script asserted content preservation by stripping every backtick/tilde
run from both versions and requiring byte equality. 12 files, 40 delimiter
lines, 40 insertions and 40 deletions, no prose touched.

**Eleven of the twelve were right, and the twelfth was caught by review, not by
the assertion.** In task 123's `c-design-plan.md` the quoted document contained
*its own* fenced prompt template, so two bare delimiters were both openers and
the heuristic paired the wrong two: the outer block closed early and the quoted
prompt rendered as prose. The byte-equality assertion is structurally blind to
it — collapsing the runs erases exactly the thing that changed — so it proves no
prose was touched and cannot prove the pairing was right. Corrected by hand, and
the tool now also asks `fence_map` for its verdict on the *result* before
writing, which is the check that would have caught it.

**Why this is in scope rather than deferred**: the alternative was shipping a
change that makes twelve tasks' statuses vanish, and failing Step 14's
"validate clean" checkbox. It is recorded here as a scope addition rather than
folded silently into a step.

**And it now has a detector.** `t/markdown-fences.t` asserts corpus-wide that no
tracked `.md` ends inside a fence. The same changeset gave both of its new Perl
rules a permanent `PerlConventions` row while the document-side defect had a
repair and nothing standing behind it; `docs/conventions/documentation.md` is
explicit that this belongs in `t/`. The test states in its own header what it
can and cannot see: the malformation is detectable only when the mis-pairing
leaves an odd delimiter count, and an even-count mis-pairing reads as well-formed
to any parser.

### Deferred checkpoint commit for Steps 1-5

The plan asks for a per-step checkpoint commit. Step 1's deliverable is a test
that **must fail** (`extract_field` returns `Decoy` before the fix), and Steps
2-4 leave the tree red until Step 5 lands. Committing those would breach the
standing rule that every commit compiles and passes its tests. Steps 1-8 were
therefore committed together at the first green point, with the hash refresh in
that same commit, so the property the per-step rule protects — no intermediate
commit reporting a sha256 mismatch — is preserved.

### One scratch tool, deliberately not committed — and one that now is

`refresh-hashes.pl` takes explicit `sha256sum` output on stdin, **refuses** a
path not already recorded, and reports (without touching) a path whose digest
already matches. It stays in scratch: it is not a `recompute-hashes` tool and
must not become one, because silencing a mismatch on a file you did not edit is
the tampering signal this manifest exists to raise.

`repair-nested-fences.pl` **is** committed, under `evidence/`, on review. The
reasoning above does not transfer to it: its content-preservation assertion is
the reusable part and the reason a repair like this is trustworthy at all, and
leaving it in scratch means the next occurrence re-derives it. The committed
version is driven by `fence_map` rather than by a private model — it refuses a
file the rule does not report unclosed, and refuses to write a result the rule
still reports unclosed — and its header states plainly that the pairing
heuristic recovers *intent*, got one of twelve wrong, and must always be
reviewed as a diff.

### One `git stash`, and what it cost

Mid-phase I used `git stash` to check a test against the pre-fix code. The pop
failed — this sandbox mounts part of `.claude/` read-only, so git could not
restore the index — leaving new files staged-but-deleted in the working tree and
several edits reverted. Everything was recovered (`git restore --worktree` from
the index for the deleted files, `git checkout stash@{0} -- <path>` for the
reverted edits, then the stash dropped), and the recovery itself caused
permission drift on four hashed files, which `cwf-manage fix-security` clamped
on sight.

Recorded because the lesson is cheap and the recovery was not: **do not `git
stash` in this environment.** To check a test against older code, run it against
an extracted tree — which is what `evidence/observe-red.pl` does, and what
Step 12's driver already had to do for the same reason.

## Review: Owner Choice (Deferred)

this record could not be verified

**State**: deferred

`cap exceeded: 1479 production lines > 1000`

The changeset helper exited 2. Per the deferred-docs contract the five reviewers
ran on the **documentation** half (6590 lines); the **code** half — every Perl
change in Steps 2-13 — is deferred to a smaller changeset and has **not** been
security-reviewed in this phase.

Two things follow, and neither should be lost:

- The security reviewer's third finding is specifically about this boundary:
  `evidence/compare-run.pl` and `evidence/compare-capture.pl` are the only new
  executables in the changeset, they live outside `.cwf/` so
  `script-hashes.json` and `cwf-manage validate` never cover them, they fall in
  the deferred half, and `evidence/README.md` — which *is* in scope — tells the
  reader to run one from the repo root. **Prioritise both in the deferred pass.**
- The write path, the base-path ladder and the `.gitattributes` derivation all
  sit in the deferred half too. The robustness reviewer read them anyway and
  reported them sound, but that was one lens reaching past its input, not the
  review the contract calls for.

## Review: implementation-exec

### Security Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec-pass2/security.md`

Pass 1 report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec-pass2/best-practice.md`

Pass 1 report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec-pass2/improvements.md`

Pass 1 report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec-pass2/robustness.md`

Pass 1 report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec-pass2/misalignment.md`

Pass 1 report: `implementation-guide/266-feature-own-markdown-fence-and-section-scanning/changeset-reviews/implementation-exec/misalignment.md`

### What the review changed

`changeset-context: present` — the changeset declared its anchor and exclusions
in-band.

All five lenses returned findings and **most were acted on**. The ones that
changed code or shipped artefacts:

| finding | disposition |
|---|---|
| improvements 1 — one of the twelve repairs paired the wrong delimiters, so a quoted block renders as prose | **APPLIED.** Verified against `fence_map`, corrected by hand, and the repair tool now asks the rule for its verdict on the result before writing. The reviewer was right and the robustness reviewer's "I checked each of the twelve" was wrong; the contradiction is what sent me to check |
| security 1 — the rejected `base-path` is echoed verbatim into a sink an agent parses | **APPLIED.** Control characters stripped, length capped. Pre-existing, but this task doubles the number of agent-read sinks, and it is the same rule this task's own `status_set` messages already follow |
| security 2 — the compensating TC23 assertion does not bind the sub it names | **APPLIED.** `.*?` under `/s` crossed sub boundaries and would have passed on any of five later `read_config()` calls. Now matched against the extracted body, with an overlay-negative alongside |
| robustness 2 — bare `text` disables git's binary detection for every file under the task-doc tree | **APPLIED.** `text=auto eol=lf`. The path scoping was argued at length and the type scoping never was; `evidence/` already holds ~20 non-markdown files |
| robustness 1 — TC-47's "must be observed failing first" had no recorded red state | **APPLIED.** Observed red against the extracted baseline (3 of 4 assertions fail, including the exact croak the design predicted), harness committed at `evidence/observe-red.pl`, and the case is now a standing test |
| best-practice 1 — the fence defect had a repair and no detector | **APPLIED.** `t/markdown-fences.t`, corpus-wide, with its own limits stated |
| best-practice 2 / robustness 3 — the NFR1 record contradicted its own spread figure | **APPLIED.** 0.101 was stale prose against a 0.115 table |
| improvements 2/3, best-practice 3 — the two evidence prose files restated each other | **APPLIED.** `comparison.md` folded into `README.md`; `nfr1-before.md` + `nfr1-after.md` merged into `nfr1.md` |
| improvements 4 — the fence rule restated in evidence prose after this task gave it one home | **APPLIED.** `README.md` now points at the roster instead |
| misalignment 2 — a committed evidence file named an absolute home path | **APPLIED.** `<repo>`, matching the elision already applied to the line above it |

**Not applied, with reason:**

- **misalignment 1** — two `§ "Heading"` citations in `b-` and `c-` that should
  be link form. Correct as a finding. Not applied because converting them means
  reopening two plan phases the owner explicitly declined to amend ("no need,
  the later edits show the way in the git history"); `d-` already carries the
  link form for the same target. Left as the superseded record, deliberately.
- **security 3** — the two new evidence executables are unreviewed and
  integrity-uncovered. Recorded above under the deferred-code section rather
  than resolved here, because resolving it *is* the deferred review.

## Pass 2 Results

Pass 1's changeset breached the review cap twice, so **only the documentation
half was ever reviewed** and the code half was deferred in both `f-` and `g-`.
At the owner's instruction the deferred half was reviewed manually: the code was
split at the production/test boundary (4034 lines total, four times the cap) and
two sequential MAPs were run against the same anchor the helper uses,
`6a981088bcf6`.

Sequential, not parallel, and for a mechanical reason worth recording: the
capture hook derives its target filename from a run marker's phase, so two
concurrent MAPs would write to the same five paths and the monotonic gate would
refuse the second set as an attempted overwrite. The two already-preserved
`testing-exec` reports were moved aside first for the same reason.

**Nine reviewers, nine `findings` verdicts, 71 findings.** Reports preserved at
`changeset-reviews/deferred-code-production/` (5) and
`changeset-reviews/deferred-code-tests/` (4).

Eleven were confirmed against source. One was **refuted by measurement**:
robustness claimed `_read_normalised_for_write` croaks "Cannot read" on a
zero-byte file, and honestly flagged that it had no Bash to check the one step
it rested on. A zero-byte `<:raw>` slurp returns `''` — defined, length 0,
errno unset — so the croak never fires and the finding collapses. The capture
hook's existing "Verified, not assumed" comment was right.

One was deferred by owner decision: `atomic_write_text`'s `0644` default, which
widens `.gitignore`/`.gitattributes` under this project's `umask 0077`. It is
not a one-liner — the helper cannot express "preserve the existing mode", and
five callers omit `mode` across four different file classes — so it went into
the Very High BACKLOG entry "Close the permission-model contradiction once and
for all" as a new write-path section, scope item 4 and a completion criterion.

### The ten fixed

| # | defect | fix |
|---|---|---|
| 1 | `t/markdownparser.t:543` `qr/TOCTOU/ && qr/…slurp/` asserted only the second pattern | two `like`s, plan 8→9 |
| 2 | four subtests `plan tests` before `plan skip_all` — croaks instead of skipping | capability probe hoisted above the plan |
| 3 | `TaskState.pm:984,989` missing the terminator rule; splice welds lines | rule applied at all four sites; TC-48 added |
| 4 | `compare-run.pl` exits 0 on a zero corpus | `corpus/count` asserted against a floor |
| 5 | `compare-capture.pl` axis 5 recorded a die as `violations 0` | shared `run_validator`, records `DIED` |
| 6 | `nfr1-measure.pl` ignored child exit status | aborts on non-zero, naming the command |
| 7 | three `gitattributes-entry.t` negatives discarded `rc` | `is($rc, 0)` — verified: a rejected base-path drops the row and the apply still succeeds |
| 8 | `%LINE_MODEL_EXEMPT` reason said "git command output" for a plan-document split | reason corrected; misleading block header rewritten |
| 9 | `t/fence-convergence.t:159` cited `evidence/tc47-observe-red.pl` | corrected to `observe-red.pl` |
| 10 | `MarkdownParser.pm` git mode `100755` | `100644`; digest unchanged, confirming mode-only |

Also removed: `compare-capture.pl`'s unused `require CWFTest::Fixtures` and its
caller-less `run_capture`. The `git ls-files` pipe close is now checked — `open
'-|'` succeeds even when git later fails, so a short corpus was reachable
silently.

### Six of the ten were one defect wearing six hats

Items 1, 2, 4, 5, 6 and 7 are all *a check that passes without measuring
anything*. They were not vestigial and were not dropped: each targeted a real
property but did not bind to it. The cause is that they assert against
**artefacts** — a POD string, a file's absence, a wall-clock number, a row
count — and an artefact assertion fails open unless you separately assert the
artefact was produced.

So every new guard was verified to bite, rather than trusted:

- **TC-48 observed RED** against the pre-fix splice — all five assertions fail,
  including the duplicate-key consequence.
- **The corpus floor** was temporarily set to 99999; the run dies instead of
  reporting a clean pass.
- **The `nfr1-measure.pl` child check** was probed with an unexecutable command;
  it aborts with `MEASUREMENT ABORTED: … exited 127` instead of tabulating a
  fast run.

### The re-run changed a committed number

The comparison was re-run three times (items 4-6 changed the drivers):
**0 deltas, negative control OK, corpus floor armed at 2511 files.** Row counts
re-pinned in `evidence/README.md` — 24646 across ten compared axes, against Pass
1's 24561 over 2501 files. The difference is corpus drift, which is exactly what
that paragraph warns about.

**Pass 1's library-level elapsed figure did not reproduce, and reversed.** It
recorded before 1.519 s / after 2.276 s. Two consecutive Pass 2 runs agree to
within 8 ms and say the opposite: before 2.220/2.222 s, after 1.562/1.554 s. A
single unreplicated wall-clock sample had been committed as a directional
finding. The correction is recorded as a replication rather than a quiet edit,
because the lesson is the n=1.

**NFR1's +30% does replicate**: an independent five-run measurement medians
1.050 s against the recorded 1.036 s. The breach stands.

The two are consistent once you notice they load different callers. The
convergence made the many-fields-per-file path *faster* (one reused fence map
instead of several walks) and the does-this-section-exist path *slower*
(`has_section` streaming → whole-file slurp). Neither number generalises to
"the library got slower"; each names its caller.

### The Pass 2 review, and a seventh instance of the same shape

The changeset helper exited 2 again — 1647 production lines — and would have
deferred code a **third** time. It is not a third body of unreviewed code: the
anchor has not advanced across two deferrals, so its window still spans the code
nine reviewers had just covered. The MAP was given the Pass 2 delta instead
(base `393b17a6`, task-document markdown excluded — 607 diff lines, inside the
cap), which is the only part that had never been reviewed. Deviation from the
skill's over-cap branch, recorded here rather than taken silently.

Five reviewers, five `findings`. Reports under
`changeset-reviews/implementation-exec-pass2/`. **The robustness reviewer found
that the Pass 2 fixes had reproduced the very defect they were fixing**, one
level up: `compare-capture.pl` now records `DIED` and `<key>|skipped` sentinels,
and `compare-run.pl` asserted on **none** of them. Both passes record the same
sentinel whenever the cause is environmental, so it produces no delta and exits
0 — with axis 5 and three fixture families never having run. The fix recorded
the right thing and asserted nothing, which is the seventh instance of this
shape in this task. `compare-run.pl` now aborts on any `DIED` or `|skipped`, and
that assertion was verified to fire by making a validator die (it reports the
sentinel in **both** passes, which is exactly the case that used to exit 0).

Also applied from the Pass 2 MAP:

- **The terminator rule got a home.** Three reviewers independently said the
  same thing: it was hand-copied at four sites in three spellings, and the
  reason two sites lacked it is that there was nothing to fail to call.
  `_replace_keeping_terminator` now owns it, `status_set` and both replacement
  branches call it, and the splice names itself as the deliberate exception
  (an insert has no line to take the state from). TC-49 covers the fourth
  site, the loose branch, which had no test — observed red first.
- **`run_validator` used `$@ ? 1 : 0`**, the falsy-error trap, in the one sub
  whose entire purpose is telling "died" from "clean". Now the `eval { …; 1 }`
  success flag, and it returns the record-ready value so no caller repeats the
  ternary. The two `SectionRefs` counters three lines below it had the same
  bare-eval conflation and now route through it too.
- **A removed `require` had left its `@INC` line behind**, putting the live
  `t/lib` *ahead of* the library under measurement and falsifying the
  `--lib FIRST` comment in the one file whose value is a trustworthy load order.
- **The `plan`-then-`skip_all` class was fixed in two files and left standing in
  five other sites** (`task-state.t` ×2, `tasklayout.t`, `phase-set-consumers.t`
  ×2). Swept, since this is where the rule got written down.
- `waitpid`'s return is checked (a `-1` would have rendered as a nonsense exit
  code and a spurious signal 127 from the diagnostic added for legibility);
  TC-48's two inlined slurps use the file's own `slurp_raw`; the `observe-red.pl`
  reference is repo-rooted; `%PHASE_SET_OWNER`'s comment now describes the five
  names it heads.

**One security finding is an owner decision, not absorbed here.** The reviewer
verified that the BACKLOG deferral rested on a false sentence of mine — that no
call site could be fixed before the helper gained mode vocabulary. Both halves
*are* individually expressible today (`apply_line_additive` already stats
`$dest` twice). The entry now carries that correction explicitly rather than a
quiet edit, plus the open decision: this task introduces a *new* `0644` host-file
destination, so either `cwf-apply-artefacts:438` gets an explicit mode now or the
new destination is accepted into the deferral deliberately.

`prove -r t/` green at 101 files / 1782 tests; `cwf-manage validate` OK.
Comparison re-run after every change: 0 deltas, corpus floor 2511, no sentinels.
`CWF::TaskState` and `CWF::Validate::PerlConventions` digests refreshed in
`script-hashes.json` in this commit.

## Deferral Check
Before marking status=Finished, verify:
- [x] All steps from d-implementation-plan.md executed
- [x] All success criteria from a-task-plan.md met
- [x] All requirements from b-requirements-plan.md addressed (if applicable)
- [x] All design guidance in c-design-plan.md followed (if applicable)
- [x] No planned work deferred without user approval
- [x] If work deferred: Follow-up task created and linked

Nothing planned was deferred. Two items were deliberately **not** done, both
already decided in `d-`: anchoring the artefact dest allowlist's prefix match
(BACKLOG'd, with the three strings that currently pass), and the four
context-inheritance sites (split to a follow-up, per `c-`).

## Status
**Status**: Finished
**Next Action**: /cwf-testing-exec
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Lessons Learned
*To be captured during retrospective*
