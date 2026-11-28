<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 313
     Window start: e11c6cd7a3a896140cd3612a8aa3f6e365f12edb   Run key: e11c6cd7a3a8-1795822435
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — Perl scratch directories come from CWF::Common::scratch_dir(313); the dry-run repo is dry-<n>/repo (Correct)

The plan is aligned apart from one minor reuse gap. The Step 4 builder is Perl, and the plan doesn't say it creates its scratch directories through the helper the tmp-paths convention names for Perl code.

**What I checked**
- **Inputs.**
  - The prior round on this file (run `e2af042a2eb1-1795820695`, marker names misalignment) raised one finding: the builder should reuse `CWFTest::Fixtures` and the test's `wf`/`fixture` subs. The current file has applied it in Step 4.
  - The design-phase finding, that the compare must follow `CWF_PAIRS`, still holds in Step 5.
  - The changeset has 0 production files. The only in-scope change is this plan's own edits, so there was no code to apply a rubric to.
  - I read the two plan-source history artefacts only as far as I needed. Nothing I assessed turned on them.
- **Alignment set.** 18 entries, 0 dropped, 1 defect (the `central-template-pool` applies-when is truncated). That entry doesn't apply: the plan touches no template or phase set.
  - `hash-updates.md`: met. A fix refreshes its `script-hashes.json` entry in the same commit.
  - `shell-hygiene.md`: met. Owner lines are short and split rather than scripted.
  - `standing-requirements.md`: met.
  - `perl.md`: does not apply. The builder is scratch and not under `.cwf/`.
  - `tmp-paths.md`: partially met. See the finding.
- **New citations checked against the source.**
  - In `t/lib/CWFTest/Fixtures.pm`: `write_file` (line 102), `create_git_repo` (720), `isolate_git` (88) and `commit_all` (865).
  - In `t/migrate-v21-to-v22.t`: the `wf` (32) and `fixture` (54) subs and the "record converters" subtest (666).
  - In `migrate-v2.1-to-v2.2`: `unsupported_text` (436), `record_disposition` (631) and `not_counted` (209–417). All exist.
- **Dead-code heuristics.** No CwF code is planned, so they find nothing.

## Findings

1. **The scratch directories should be created with `CWF::Common::scratch_dir`, not a hand-rolled guard.**
   - **Where:** Step 3 (create `rehearsal/` "with the tmp-paths guard") and Step 4 (each `rehearsal/dry-<n>/` "made with the tmp-paths guard"). The second is made by `build-900.pl`, which already loads the tip's `.cwf/lib`.
   - **What is wrong:** `.cwf/docs/conventions/tmp-paths.md` says code that creates scratch directories goes through `CWF::Common::scratch_dir($num)`. That is the one Perl implementation of the base and parent checks: mkdir, then an `lstat` recheck that rejects a symlink. The plan leaves "the guard" unnamed. A Perl builder is then likely to re-implement it, possibly with a plain `stat` that follows a symlink, which is the case the convention warns against.
   - **Fix:** in `build-900.pl`, get the leaf from `scratch_dir(313)`, then `mkdir 0700` the `rehearsal/` and `dry-<n>/` levels under it. Reserve the literal `mkdir -m 0700 -p` form for any shell-side creation. `create_git_repo` puts the repo at `dry-<n>/repo`, so the plan's paths should say so.

   Grade: Correct, minor

Otherwise the plan reuses the shipped installer, updater, migration and test fixtures, and uses existing tests as evidence rather than adding new ones.

```cwf-review
state: findings
findings: 1
summary: the scratch rehearsal builder loads the CwF library but would hand-roll the scratch-directory symlink guard instead of calling the library's scratch_dir helper that the tmp-paths convention names for Perl code
```