<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 281
     Review anchor: 1537fa3942cdfc63e39ec3a70cb32a09cbb85a4f   Run key: 1537fa3942cd-1790153363
     Over cap: yes
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

## Misalignment review: Task 281, implementation-exec changeset

I reviewed the whole file, all 3927 lines, including the BACKLOG.md and CHANGELOG.md entry moves.

**The alignment set is degraded.** Its header shows `defects: 1`: the `central-template-pool` entry's `applies-when` was truncated. As far as the truncated text shows, this change does not meet it: no template is edited and no phase-set handling changes. I can't fully rule it out, because part of the condition is missing. `filtered: wf-phase` means that entry was held back by its Applies-to glob.

**Entries whose condition was met and which the change follows:**
- `hash-updates.md`: all nine modified hashed files have refreshed digests. `CWF::ReportPreserve` is registered without a permissions key, the same as its sibling libraries.
- `perl.md`: `use utf8;` is present, only core modules are used (Digest::SHA, Encode, Fcntl, File::Path), and directories are read with `opendir`/`readdir`.
- `tmp-paths.md`: the capture record's path comes from `_scratch_levels`, not a hand-built path.
- Two findings from the previous misalignment round are fixed. The ledger and the capture record now share one reader, `_read_bounded_text`. `preserved_state` sits next to `compose_header`, so the header has one writer and one parser.
- `git-path-output.md` does not apply here. The only git call without `-z` is in `t/`, which is outside its Applies-to.

### Findings

1. **plan-review.md still documents the old preserved-report header.** The section "The header, and the Author Response block" (`.cwf/docs/skills/plan-review.md:760-778`) shows a header with no `State:` line. It also says "The helper writes this header". `compose_header` now writes a `State:` line, and the writer is `CWF::ReportPreserve`, which has two callers. The diff edits plan-review.md around lines 715-727 but not this section, so the file now disagrees with the updated glossary and with `security-review.md`. Convention: `docs/conventions/design-alignment.md` §3 says moving a responsibility from one artefact to another is audited like a rename.

2. **A sibling helper still points at `_over_cap_of`'s old home, and the two readers no longer match.** `cwf-record-code-review-disposition:288-294` says its reader is "DELIBERATELY THE SAME SHAPE AS review-report-preserve's `_over_cap_of`". That function has moved to `CWF::ReportPreserve` and gained O_NONBLOCK and a regular-file test. The sibling, `breach_window_of` at `:316`, has neither, so the "same shape" promise no longer holds. Its stated reason for keeping a copy ("both readers are script-private") is also out of date now that one reader lives in a library. Convention: `docs/conventions/design-alignment.md` §3.

3. **`classify_dir` spells both report paths itself instead of using the path functions that already exist.** At `.cwf/lib/CWF/SecurityReview.pm:385-393` it:
   - scans the preserved run directory with the pattern `/\A([a-z-]+)\.md\z/`;
   - builds `"$_-review-output-$phase.out"` by hand.

   `CWF::Common.pm:742-749` calls `preserved_report_path` "the one place the PRESERVED report's path is spelled". `ReportPreserve.pm` argues for the same single source. `plan-round-resolve:585` does it properly, calling `preserved_report_path` once per lens. `classify_dir` already has `\@expected`, so it can do the same, and it can use `review_report_path` for the scratch name. The comment at `Common.pm:745` still names `review-report-preserve` as the writer.

4. **`security-review-classify` re-parses the scratch directory name and reads the run marker a second time.** At `:284` it copies `run_attribution`'s `task-N` pattern (`SecurityReview.pm:244-247`). It then reads the marker through `preserved_run_dir`, which ignores the marker's expiry time. Meanwhile `classify_dir` reads the same marker through `run_attribution`, which applies the default expiry. So one run of the classifier reads the same marker under two expiry rules. Returning the task number from `run_attribution`, or having `classify_dir` derive the preserved directory itself, would keep one reading. Separately, the `eval { require CWF::ReportPreserve }` there does not actually defer loading: `CWF::SecurityReview` already loads the module at compile time.

5. **There are now three near-identical guarded file readers.**
   - `read_octets` in ReportPreserve.
   - `read_existing` in ReviewCapture, now raw with O_NONBLOCK and a regular-file test. Compared with `read_octets`, it has no fstat-length short-read check, and it handles a failed fstat the opposite way: `!@st` proceeds, where `read_octets` refuses.
   - `_read_bounded_text` in Common, the decoding twin.

   `read_octets` is a general-purpose reader but lives in the writer module, so the classifier now loads the writer's dependencies just to read a file. Suggestion: move it into Common next to `_read_bounded_text`, and have it keep the errno so `read_existing`'s three-way result (read / absent / couldn't tell) can be built on it.

6. **`review-report-preserve` checks the file's age with `lstat` and then opens it.** At `:279-280` it takes `lstat $src` for the mtime, then opens the file with `read_octets`. That is the look-up-then-open pair the codebase explicitly rules out (`ReviewCapture.pm:227-229`: "The mtime comes from an fstat on the descriptor already open, never from a second stat"). It is also another hand-written "is this report from the current run" check. Having `read_octets` return the fstat mtime would fix both.

7. **The new glossary entry uses "provenance" in a sense the glossary does not define.** The new *capture record* entry opens "A [provenance](#provenance) record". But `#provenance` (`.cwf/docs/glossary.md:218-231`) defines only two senses: the trust label on an alignment entry, and where a vendored script came from. It says which sense applies depends on whether the subject is an alignment entry or a shipped file. "What wrote a scratch report" is a third sense that isn't recorded there, so the link leads to a definition that doesn't match. Either add the sense to `#provenance`, or link only `#writer-marker`. Source: `.cwf/docs/glossary.md`.

8. **Minor issues:**
   - `capture_record_path` is a third copy of the `run_marker_path`/`run_ledger_path` body (`Common.pm:821-837`). That reaches the rule of three.
   - `append_diagnostic`'s contract says every append is a best-effort diagnostic whose failure is swallowed. It now also appends the capture record, where a failed append aborts the capture. Reusing it is right, but the comment should say so. Relatedly, `$LEDGER_MAX_BYTES` now also caps the capture record, so the name is too narrow.
   - The doc comment for `run_attribution` (`SecurityReview.pm:187-191`) still says it returns two values; it now returns three.

All findings are advisory.

```cwf-review
state: findings
summary: plan-review.md still documents the preserved header without the new State line; a sibling helper cites _over_cap_of at its old home and lost same-shape parity; classify re-spells the preserved-report layout and task-dir grammar instead of reusing their single derivations
```