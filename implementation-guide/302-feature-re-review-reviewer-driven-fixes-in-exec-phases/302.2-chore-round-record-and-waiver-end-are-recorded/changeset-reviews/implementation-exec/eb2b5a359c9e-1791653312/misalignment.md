<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 302.2
     Review anchor: eb2b5a359c9e605c308b684b014b2c11096a98cd   Run key: eb2b5a359c9e-1791653312
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: Task 302.2, implementation-exec (round 6)

**The alignment set is degraded.** Its header shows `defects: 1`, because the `applies-when` of `central-template-pool` is truncated. This change touches no template and no phase set, so I judged that entry not to apply. The set is still knowingly incomplete.

**Entries checked where their condition holds:**
- `.cwf/docs/conventions/hash-updates.md`: every recorded file the diff touches has a refreshed entry: security-review.md, plan-review.md, ArtefactHelpers, Common, ReportPreserve, SecurityReview, TaskState and the five helpers. Neither SKILL.md is recorded. I did not check that the new sha256 values match the files. That needs a hash computation or `cwf-manage validate`, and my grant has neither. It is the validate gate's check, not this lens's.
- `docs/conventions/perl.md`: no finding. Only core modules are used (`Errno`), along with `split /^/`, `opendir`/`readdir`, and `capture_git` with its status checked.
- `docs/conventions/git-path-output.md`: no finding. `stage()` keeps `ls-files -z`.
- `docs/conventions/cross-doc-references.md`: no finding. The new `../sandboxing.md` link uses the link form and resolves.
- `.cwf/docs/glossary.md`: there is no term for the round record or for `Reviewers skipped`. The parent plan gives glossary work to 302.5, so I have not counted it.
- `decimal-hierarchical-numbering`, `wf-phase`, `design-alignment`, `shell-hygiene`, `tmp-paths`: no finding.
- Round 5's three misalignment items are fixed: one `$DIGEST_LINE_RE`, the round table's plan entry taken from `%PLAN_SHAPED`, and `run_key_epoch` beside `run_key`. I have not re-raised items earlier rounds decided.

Reuse is otherwise good. The new `--skipped` value has one grammar and one closed reason set (`parse_skipped`, `skip_reason_state` in Common), and both helpers use it. `_task_reference_delete` mirrors `_task_reference_set`. Round-5 additions introduced three small divergences.

**Findings (all low; advisory):**

1. **`reviewers_skipped_get` breaks the return contract of the roster reader it pairs with.** `reviewers_launched_get` is documented to return "canonical headings, not the lowercase tokens it validates", so callers never convert case. The new `reviewers_skipped_get` reads a field in the same `## Task Reference` section but returns lowercase lens tokens. Both new consumers then convert by hand, and differently:
   - `round_record_of_wf` builds `%launched = map { lc($_) => $_ }` for the roster but indexes `$states->{ $lens_of{$lens} }` for the skipped list.
   - `review_record_masked` uses `map { $lens_of{ $_->[0] } } @$skipped`.

   Fix: return the heading form, as the other reader does, or state why it differs.

2. **`cwf-record-reviewers` repeats the roster canonicalisation in the script.** Its overlap check normalises names inline with `lc s/\A\s+|\s+\z//gr`. That is the third copy of the trim-and-lowercase rule; the other two are `reviewers_launched_get` (TaskState.pm ~864) and `reviewers_launched_set` (~1573). The "not both launched and skipped" rule itself now exists in three places: `cwf-record-reviewers`, `review-report-preserve` and `compose_round`. Fix: put the check in CWF::TaskState, which already holds the canonical form, for example in `reviewers_skipped_set` or a single setter for both lines. The CLI would then not need its own canonicaliser. (R3, `.cwf/docs/conventions/standing-requirements.md`.)

3. **`$WINDOW_PREFIX_RE` is called "the one spelling of that grammar", but the producer has its own.** `security-review-changeset` writes both records with separate `sprintf` formats (lines 1680 and 1693), not tied to the regex. Common.pm's own rule, which `compose_round` follows, keeps "the writer's half of the grammar, in the same file as the parser" (see `run_marker_text`). Fix: add a small composer beside the regex for the producer to call, or correct the comment. This is the lowest of the three: a drift would fail closed, and `t/closure-gate.t` runs the producer against the parser.

Files: `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskState.pm`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/cwf-record-reviewers`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Common.pm`, `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset`

```cwf-review
state: findings
summary: the skipped-lens reader returns lowercase names where the roster reader it pairs with returns headings, so each caller converts by hand; the record-reviewers helper re-implements roster name normalisation for its overlap check; the window-record producer still has its own sprintf spelling of a grammar now called the one spelling
```