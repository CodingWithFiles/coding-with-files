<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec (PASS 2)   Task: 266
     Subject: the Pass 2 code delta only -- base 393b17a6 (the g- checkpoint)
     to the working tree, task-document markdown excluded. The helper's own
     window was over-cap (1647 production lines) solely because the review
     anchor had not advanced across two deferrals; the code inside that window
     was reviewed manually earlier this pass by nine reviewers, preserved under
     changeset-reviews/deferred-code-{production,tests}/.
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

## What I checked

I read the changeset, then went to the current on-disk state of each file it touches and grepped for the helpers and idioms already living in the area: `CWF::TaskState`'s terminator handling (`grep '\\n\\z'` across `.cwf/`), `t/fence-convergence.t`'s own test helpers, `compare-capture.pl`'s helper subs, and whether the removed subs/`require` had surviving callers.

Most of this changeset reduces rather than adds, and does so by the right mechanism. `compare-capture.pl` extracts `run_validator` once and calls it four times rather than repeating a bare `eval` per axis; it deletes `sub run_capture` and `require CWFTest::Fixtures`, both of which I confirmed have zero remaining references in the file. `PerlConventions.pm` moves a misplaced comment block to the list it actually describes and adds one exemption entry — no new code at all. The BACKLOG change folds the write-path half into the existing permission-model entry and explicitly argues why it is not a ninth entry, which is the reuse-correct choice. `t/markdownparser.t` splits a broken `qr/A/ && qr/B/` into two `like()`s, which is the minimum correct edit. Three findings remain, one of them non-trivial.

## Findings

**1. `TaskState.pm:987-988` is a verbatim copy of `TaskState.pm:965`.** The added loose-key branch writes

```perl
$lines->[$loose] = ($lines->[$loose] =~ /\n\z/) ? $new : ($new =~ s/\n\z//r);
```

which is character-for-character the strict branch at `:965` with only the index variable changed. The added comment even states the shared rule ("Same terminator rule as the strict branch above and as status_set. All four write sites in this sub now carry it") — that comment is doing the work a two-line sub should do, and it now has to be kept true by hand at four sites. `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm` already has three expressions of one rule: `:430-431` (`my $eol = … ? "\n" : ''`), `:965`, `:988`, plus the new move-the-absence variant at `:1006-1009`. A `_replace_keeping_terminator($lines, $idx, $new)` collapses `:965` and `:988` to one call each and gives `:1006` something to name its exception against; `status_set` can then be read as the same rule rather than as a lookalike. This is the Rule-of-Three threshold crossed by this diff, not before it (R3).

There is also a structural collapse available: both replacement branches differ only in which scan found the index. `my $idx = $line_idx; ($idx) = _task_reference_key_scan(...) unless defined $idx;` followed by one replace / one insert would remove the nesting entirely, with the idempotent early return staying inside the strict-found guard where it belongs. Optional; the helper alone fixes the duplication.

**2. `t/fence-convergence.t` TC-48 re-implements the file's own `slurp_raw`, twice.** The new subtest hand-rolls `open my $fh, '<:raw', …; do { local $/; <$fh> }; close` at `:206-208` and again at `:224-226`. `sub slurp_raw` is defined in the same file at `:287` with identical semantics (`<:raw`, `local $/`) and is already called twelve times from `:320` onward — including inside subtests that sit only 200 lines below the new one. Six lines become two. The pre-existing inline copies at `:167-169` and `:263-265` are precedent for the mistake, not licence for it: this diff is where a third and fourth copy get added rather than the helper reused (`/home/matt/repo/coding-with-files/t/fence-convergence.t`).

**3. `compare-capture.pl` — the new helper stops one step short, leaving repeats at every call site.** `run_validator` returns `(\@v, $died)`, so each of the four consumers then repeats `$died ? 'DIED' : scalar @…` (`:188`, `:235`, `:281`, `:282`, `:298` — five occurrences) and three of them add `my @v = @$vs;` (`:189`, `:278`, `:297`) purely to iterate. The same diff already demonstrates the terser form at `:236`, which iterates `@$vs` directly. Returning the record-ready count as a third value (`$died ? 'DIED' : scalar @v`) removes the ternary from four of the five sites, and dropping the three array copies removes three more lines, with no behaviour change (`/home/matt/repo/coding-with-files/implementation-guide/266-feature-own-markdown-fence-and-section-scanning/evidence/compare-capture.pl`). Lowest priority of the three — it is evidence scaffolding, not shipped code.

## Considered and not raised

- The three `rec(…, "…|skipped", 'git-unavailable')` sites added in `compare-capture.pl` look like duplication but each is a single `rec` call in a different control structure with a different axis key; a helper would be longer than the calls it replaces.
- `$CORPUS_FLOOR = 100` in `compare-run.pl` duplicates the literal `100` in `t/markdown-fences.t:53`. Sharing a constant across a permanent test and a task-local evidence script would create a dependency in the wrong direction; the comment already cross-references it, which is the right amount of coupling.
- The `MarkdownParser.pm` mode change `100755 → 100644` adds nothing and needs no hash update (content unchanged) — correct as-is.

```cwf-review
state: findings
summary: a new write site copies an existing terminator-preserving line verbatim and a new test re-implements its own file's raw-slurp helper twice, so one two-line extraction plus two call-site swaps remove three copies
```