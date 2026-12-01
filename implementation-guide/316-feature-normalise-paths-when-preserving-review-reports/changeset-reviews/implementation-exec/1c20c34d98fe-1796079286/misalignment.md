<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 316
     Window start: 1c20c34d98fe054084dc33ea51a1e0b828f245b8   Run key: 1c20c34d98fe-1796079286
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- misalignment-1: applied (preferred option) — the author-fixable cases (a raw copy, an Author Response naming a path, an edited stub) now refuse with their own cause, `copy-not-normalised`, with its remedy; `source-diverged` keeps its provenance meaning. POD, security-review.md (with `location-undetermined`) and plan-review.md updated; hashes refreshed (Correct)

## Assessment

I read the changeset from lines 1–665 (the code, docs and hash manifest) and from 7493 to the end (this task's phase files, part of the historical redaction, and the tests). The rest of the redaction hunks in the old `implementation-guide/` and `BACKLOG.md`/`CHANGELOG.md` I only sampled.

**Alignment set:** 17 entries, `dropped: 0`, `defects: 1`. The defect is `central-template-pool`, whose `applies-when` was truncated. No template or phase set changes here, so it does not affect this review.

**What the change does well:**
- **Reuse.** `private_locations` builds on existing pieces: `scratch_parent`, the root that `find_git_root` and the hook already derive, and `encode_project_dir`. That encoder moved to `CWF::Common` without a re-export, and every caller was updated (`ActiveHours.pm`, `t/active-hours.t`, `t/cwf-active-hours.t`).
- **One writer.** `preserve_lens` stays the only writer, and it keeps the existing `(undef, $cause, $detail)` refusal form.
- **Existing seams and helpers.**
  - The `$HOME_OF` test hook works like the existing `$CWF::Common::SCRATCH_BASE`.
  - The warning uses the same `[CWF] WARNING:` prefix as `SecurityReview.pm`.
  - The raw-copy check reuses `body_bound`. Its use of the file's own body bound was a deliberate answer to last phase's misalignment finding, recorded in that round's `resolutions`.
- **`docs/conventions/perl.md`:** satisfied. `Cwd` is a core module, `use utf8` is present, and there is no new I/O outside `CWF::IO`.
- **`.cwf/docs/conventions/hash-updates.md`:** satisfied. All eight changed files that are in the hash manifest have their hashes refreshed in this diff, and no test or task file is in the manifest.
- **`.cwf/docs/conventions/tmp-paths.md`:** the placeholder edits keep the scheme intact. The new exemption allowing redaction of old task files is stated in the convention itself.
- **Glossary:** the new rewrite forms (`<scratch>`, `./`, `<repo>`, `~`, `-~`) match the placeholders used in the old-file redactions.
- **Test driver copies:** the test that runs the helper inside a test process with a forced lookup failure now exists in two test files (`t/review-report-preserve.t`, `t/v22-rounds.t`). That is below the rule-of-three threshold, so it is not a finding.

**Where it diverges:** the change gives a new meaning to an existing refusal code without updating the docs that tell the caller what to do when they see it.

## Findings

1. **`source-diverged` now covers problems the author can fix, but the docs still say: don't re-run, report it to the owner**
   - **Where in the diff:** the preserved-copy branch of `.cwf/scripts/command-helpers/review-report-preserve` and its POD entry for `source-diverged`.
   - **What changed:** the helper now refuses with `source-diverged` in three new cases:
     - a hand-back copy written before this change, still holding a raw path;
     - an Author Response that names a private path;
     - an Author Response stub that was edited.
   - **The new remedy:** "remove the path from the Author Response, or run a new round". The first option means editing the copy and running the helper again.
   - **The existing docs say the opposite, and were not updated:**
     - `./.cwf/docs/skills/security-review.md` § "Preserving the reports" (around lines 1124–1133) calls `source-diverged` a provenance refusal meaning "something wrote where it should not have". It says: "Do not re-run to clear any of them … Report it to the owner."
     - `./.cwf/docs/skills/plan-review.md` lines 772–774, unchanged, say a re-run "will not clear and must not be made to: something wrote to scratch that the capture path did not". The new paragraph in the same file (lines 813, 818) gives the opposite remedy for the same code.
   - **Effect, both ways:**
     - An orchestrator following those docs escalates an author's own path mention to the owner as possible tampering.
     - Once callers learn that `source-diverged` is often harmless, a real tampering signal gets treated as noise.
   - **Conventions concerned:**
     - The helper's cause list is meant to be closed: callers act on the code, never on the wording. That only works if each code has one meaning.
     - `./.cwf/docs/glossary.md` (preserved report) describes that cause list as the contract.
   - **Fix, preferred:** add a separate cause code (e.g. `copy-not-normalised`) with its own remedy, and leave `source-diverged` meaning provenance only.
   - **Fix, alternative:** update both docs to split the author-fixable cases from the provenance case. `security-review.md` is in the hash manifest, so editing it means refreshing its hash.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
summary: the preserve helper now refuses an author-fixable path in a kept copy with the provenance cause whose shipped guidance says never re-run and report tampering to the owner; a distinct cause token or reconciled docs are needed
```