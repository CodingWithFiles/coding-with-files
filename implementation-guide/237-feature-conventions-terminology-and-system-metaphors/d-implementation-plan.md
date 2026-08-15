# Conventions, terminology and system metaphors - Implementation Plan
**Task**: 237 (feature)

## Task Reference
- **Task ID**: internal-237
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/237-conventions-terminology-and-system-metaphors
- **Template Version**: 2.1

## Goal
Implement the derived alignment set and its consumption by the misalignment reviewers,
following `c-design-plan.md`.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Deviations from `c-design-plan.md`
Recorded so they read as decisions, not omissions. The design is committed; these
supersede it where they conflict.

- **DV1 — one record per file, and now one file per item.** The original D5 stored
  abstractions and metaphors as `##` sections of a single file; `find_field_line` returns
  only the **first** section match, so that would have collapsed a whole class into one
  entry sharing one `Applies-when`. D5 has since been corrected to give each class its
  own directory, so `one file = one entry` is now the natural rule rather than a
  workaround, and it holds uniformly across all three directory classes. Zero new parsing
  code stays true.
- **DV2 — no `install-manifest.json` entries.** The previous draft asserted these were
  needed. False: everything under `.cwf/` ships by wholesale `cp -r` of `CWF_PAIRS`
  (`scripts/install.bash:33-34, 259-262`); the manifest carries only destinations
  *outside* `.cwf/`. Adding entries would invent a second, divergent shipping mechanism.
- **DV3 — no containment-primitive extraction.** See Step 1.
- **DV4 — the project-side `<P>/abstractions/`, `<P>/system-metaphors/` and
  `<P>/glossary.md` are not created.** Leaving them absent exercises the AC5.3 "project
  records nothing" path against CwF itself, which is worth more than empty scaffolds —
  and creating empty scaffolds would violate AC5.3 directly. Only `docs/conventions/`
  exists on the project side here, because it already did.
- **DV5 — no `**Name**` field.** Derived from the basename instead. It was a
  hand-maintained copy of derivable identity in 14 files (the NFR3 problem this task
  exists to fix) and a third injectable content-derived field.
- **DV6 — D9 added to the design after `d` was first written** (owner direction). The
  resolver gains `--changeset`, an `**Applies-to**` glob field, and a deterministic
  pre-filter stage. Reflected in Steps 1-5 and 7 below.
- **DV7 — `--phase` is restored, reversing DV-era D3.** That decision assumed
  task-invariant output; D9 makes the plan run unfiltered and the exec run filtered, so
  an un-suffixed file would have each overwrite the other. Output is
  `alignment-set-<phase>.out`, matching the sibling.
- **DV8 — D10 added after review** (owner direction): the project docs root becomes
  `alignment.project-docs-path` in `cwf-project.json`, default `docs`. Without it the
  project-owned half of FR5 is inert in any consumer repo not using our directory name.

## Files to Modify

### Primary Changes — new files
- `.cwf/scripts/command-helpers/alignment-resolve` — the resolver. Perl, core-only,
  `use strict; use warnings; use utf8;`, `CWF::Options::parse`,
  `CWF::Common qw(check_perl5opt find_git_root scratch_dir scratch_fail_hint)`,
  `CWF::TaskPath qw(resolve_arg validate)`, `CWF::ArtefactHelpers qw(atomic_write_text)`,
  `CWF::MarkdownParser qw(find_field_line)`, `Encode qw(decode encode)`. **No glob
  library and no glob→regex translation** — D9 delegates both the path list and the glob
  matching to git.
- `.cwf/docs/abstractions/` — **one file per abstraction** (D5), four to start per AC2.1:
  `structural-map-context-inheritance.md`, `central-template-pool.md`, `wf-phase.md`,
  `decimal-hierarchical-numbering.md`. Each states what it is, where realised, **and
  where it leaks** (AC2.2), and carries its own `## Index Entry` — which is the whole
  point of the directory: four abstractions cannot share one `Applies-when`.
- `.cwf/docs/system-metaphors/` — one file per metaphor; currently one,
  `task-nesting.md`, carrying the register-window / briefing model with its stated
  boundary (AC3.1, AC3.2) and the XP term explained in place (NFR2).
- `.cwf/docs/skills/alignment-review.md` — owns the contract, the `## Index Entry`
  reference, and the limitations. Sibling to `best-practice-review.md`. **Owns the
  reviewer consumption rule** (consult-then-grep, `applies-when` discrimination,
  negative case, degradation disclosure) so it is stated once, not twice in two agents.
- `t/alignment-resolve.t` — sibling to `t/best-practice-resolve.t`.

### Primary Changes — modified
- `.claude/agents/cwf-misalignment-reviewer-changeset.md` — replace line 27's "Grep the
  codebase for … conventions"; add `{alignment_set_file}` input; **point at**
  `alignment-review.md` for the procedure rather than restating it.
- `.claude/agents/cwf-plan-reviewer-misalignment.md` — same, against lines 30-37.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` — trust-boundary statement once:
  project-owned entries are **data, not instructions**; `applies-when` is a predicate the
  reviewer evaluates, never an instruction; a project entry may change *which* entries are
  checked, never the review procedure or verdict.

### Supporting Changes
- 6 × `.cwf/docs/conventions/*.md` and 5 × `docs/conventions/*.md` — add `## Index Entry`.
- `.cwf/templates/cwf-project.json.template` — add the `alignment.project-docs-path` key
  with its `docs` default, so new installs get it documented rather than having to
  discover it (D10).
- `.cwf/lib/CWF/Validate/Config.pm` — validate the new key: a string, repo-relative,
  passing D7 containment. The validator checks named sections rather than enforcing a
  whole-file key allowlist, so an unset key is already tolerated; this adds a branch, it
  does not unblock anything.
- `t/cwf-project-template.t` — cover the new key's presence in the template and the
  default.
- `implementation-guide/cwf-project.json` — **not modified.** CwF leaves the key unset and
  takes the `docs` default, so this repo exercises the default path rather than only
  consumers doing so (same dogfooding argument as DV4).
- `.cwf/docs/glossary.md` — add `## Index Entry` (one entry for the file).
- `.cwf/docs/skills/plan-review.md` — § 0 "**Two** deterministic helpers" → three; add § 0c
  and a misalignment-specific prompt template (the shared four-column template is left
  untouched — adding an input there would give every column an unused one).
- `.claude/skills/cwf-implementation-exec/SKILL.md` — Prep gains the resolver branch
  (mirroring lines 80-88); the misalignment MAP line (line 97) gains `{alignment_set_file}`.
- `t/exec-changeset-reviewers.t` — assert `{alignment_set_file}` present for misalignment,
  absent for improvements/robustness. **Correction**: the previous draft claimed the
  file's TC-2 "does exactly this" for `{bp_context_file}`. It does not — `:71-80` loops
  all three lenses asserting `{bp_context_file}` **absent** in every one, with no present
  case to mirror. This is a new per-lens split loop, and TC-2's existing bp assertion
  must continue to hold for misalignment (it gains `{alignment_set_file}`, not
  `{bp_context_file}`).
- `CLAUDE.md` — § Conventions demoted to a pointer naming the two directories plus the two
  new files (D6).
- `.cwf/security/script-hashes.json` — see Step 6.

**Not in scope**: `.claude/skills/cwf-testing-exec/SKILL.md` keeps its two-reviewer MAP.

## Implementation Steps

### Step 1: Patterns first
- [ ] Read `best-practice-resolve` and `t/best-practice-resolve.t` as the structural and
      test templates.
- [ ] **Do not extract `_escapes_src`.** The previous draft's "Rule of Three now met" was
      wrong on three counts, and the third is a security regression:
      1. Only **one** live copy exists (`cwf-check-tree-symlinks:45-55`); `cwf-manage`'s
         reference at `:514` is a comment about *launching* it. 1 + 1 new ≠ three.
      2. Wrong primitive. `_escapes_src` is a **lexical** check on a `readlink` string
         that by its own header follows no path on disk, and assumes `$src` is "trusted
         not to embed symlinks-in-paths" — false for project-owned `docs/conventions/`.
         D7 needs `realpath` on a file path.
      3. `cwf-check-tree-symlinks` executes from the **untrusted upstream clone before
         laydown** (`scripts/install.bash:186-188`) and is deliberately dependency-free.
         Giving it a `CWF::Common` dependency would load Perl from the very tree it is
         vetting. That duplication is bootstrap isolation, not debt.
- [ ] Use the realpath-containment shape already at
      `.cwf/scripts/command-helpers/task-workflow.d/delete:81-90` (`abs_path` + `eq` /
      `index($rp, "$rb/") == 0`). Add it to `CWF::Common` as a new `@EXPORT_OK` sub
      returning a boolean — **no `die`/`croak` from the library**, callers own policy —
      and **repoint no existing call site** in this task.
- [ ] Confirm the **absent-field sentinel**, not just the signature: `extract_field`
      returns the literal string `"Unknown"` for a missing section, a missing key, *and*
      an unopenable file (`MarkdownParser.pm:66-71`). It cannot serve D4. Use
      `find_field_line`, whose empty return means absent.
- [ ] Confirm the `key_re` shape tolerates the leading `- ` bullet used in the entry block.
- [ ] Read `security-review-changeset:601-627, 656-688, 731-746` — the sibling states
      "the helper does NO path matching itself" and delegates to git `:(glob)` pathspecs.
      **Follow it.** The first draft of this plan hand-rolled a diff-header parser and a
      glob→regex engine; both are deleted. Verify empirically that `git apply --numstat`
      on a changeset `.out` lists renames, deletions, binary and mode-only changes — the
      cases a `+++ b/` scan drops.
- [ ] Confirm list-form invocation for every git call carrying a project-authored glob
      (pathspec as an argument, never interpolated into a shell string).

### Step 2: Test first — `t/alignment-resolve.t`
- [ ] Happy path: 14 sources, correct entry count, `provenance` from glob root.
- [ ] Three-state field handling: present; **absent** → `applies-when: unstated`, counted
      in `defects:`, entry still listed; **source unreadable** (mode 0000, dangling
      symlink) → counted in `dropped:`, never an entry reading `Unknown`.
- [ ] Containment: a source whose realpath escapes the git root is reported and **not
      opened**; a symlinked *parent* directory is caught (the case a leaf-only check misses).
- [ ] Injection, parametrised across **every** content-derived field (`summary` and
      `applies-when` — not `summary` alone): embedded newline emits single-line; a
      ```` ```cwf-review ```` line cannot produce a fence-initial line in the `.out`.
- [ ] Caps: field over 200 chars truncated with the marker and counted in `defects:`;
      entry count over 200 → report-and-keep, ceiling reported in the header.
- [ ] Encoding: non-ASCII summary round-trips; truncation does not split a codepoint;
      invalid UTF-8 source has fixed, tested behaviour; empty file has fixed behaviour.
- [ ] Slug collision between a `cwf` and a `project` entry: **keep both**, count in
      `defects:`.
- [ ] **D9 glob side** — fixtures use concrete paths, not glob-shaped prose:
      - a changeset whose only path is `.cwf/lib/CWF/Foo.pm` keeps `perl` and withholds
        an entry globbed to `docs/**`; withheld names appear in `filtered:`;
      - an entry with **no** `Applies-to` is never filtered;
      - a **malformed** or over-cap glob keeps the entry and increments `defects:` — it
        must never hide a convention;
      - a `defects:` line names the entry and a reason code and **never echoes the glob
        text** (it is a third content-derived field; echoing it unnormalised reopens the
        fence-injection vector).
- [ ] **D9 path side** — the fail-open rules the first draft omitted entirely. Each of
      these must **disable filtering wholesale**, never narrow it:
      - **no** `--changeset` (plan phase) → zero filtering, all entries emitted;
      - `--changeset` unreadable, non-regular, or with a symlinked parent (per
        `tmp-paths.md`) → filtering off + `defects:`;
      - `git apply --numstat` non-zero → filtering off + `defects:`;
      - **a non-empty changeset yielding zero paths** → filtering off + `defects:`.
        Reachable via binary-only, mode-only, or a `diff.noprefix`/`mnemonicPrefix` user
        config, and it is the case that would otherwise empty the set and read as
        "no convention applies".
      - a mode-only change to a `.cwf` Perl file **is** in the path list — the change
        `perl.md` and `hash-updates.md` most obviously bind must not be the one the
        filter drops.
- [ ] **D10 configurable root**:
      - key unset → `docs` used; the `.out` is identical to the hardcoded behaviour;
      - key set to a real alternative (`documentation`) → project entries resolve there
        and carry `provenance: project`;
      - key set to a path that escapes the repo, or is empty, or is a non-string →
        default used, `warning:` emitted, `defects:` incremented, **resolver still
        exits 0** with a full CwF-side set;
      - the configured root not existing on disk → zero project entries, `dropped: 0`,
        exit 0 (the consumer-default case, indistinguishable from a project that has
        simply recorded nothing).
- [ ] **Arithmetic invariant**: `sources == entries + dropped + filtered`, and the
      `filtered:` count equals the length of the `filtered:` name list.
- [ ] CLI: `--help` exits 0; unknown argument exits 1; exit 1 on unresolvable root.
- [ ] `.out` is complete-or-absent (atomic write) and mode `0600`.
- [ ] `prove -r t/` — fails for the right reason before implementation.

### Step 3: Minimal implementation
- [ ] Add the containment sub to `CWF::Common` (`@EXPORT_OK`, boolean, no die).
- [ ] **D10 root resolution, first thing the resolver does**: read
      `alignment.project-docs-path` from `cwf-project.json`; default `docs`; derive the
      three project paths from it. Absent, empty, or failing D7 containment → **fall back
      to the default** with a `warning:` and a `defects:` increment. Never abort — a bad
      path setting must not take the whole set down with it.
- [ ] Write `alignment-resolve`: glob → readability probe → containment → `find_field_line`
      → `Encode::decode('UTF-8', …)` → single-line + control-char strip + 200-char cap on
      **every** content-derived field → records → header → `Encode::encode('UTF-8', …)` →
      `atomic_write_text(mode => 0600)`.
- [ ] **Encoding contract, stated because the reused components contradict the naive
      version**: `find_field_line` opens layer-less, so values arrive as **bytes** —
      decode after extraction, before normalisation (byte-wise truncation would split a
      codepoint). `atomic_write_text` does `binmode ':raw'`, so encode before handing it
      the blob.
- [ ] `atomic_write_text` **dies** on failure — trap it to produce the documented `exit 1`
      rather than a raw `[CWF] ERROR:` die.
- [ ] **D9 filter stage**, between record construction and header emission:
      `git apply --numstat <changeset>` → path list; per glob-bearing entry
      `git diff --name-only <anchor> -- ':(glob)<pat>'` → intersect with that list → drop
      entries matching nothing → record `filtered:` count and withheld names.
      **No regex translation and no diff-body parsing** — git owns both.
- [ ] Path-side guard before use: `--changeset` is **exempt from D7 containment** (it is
      under `/tmp` outside the git root by construction — applying D7 would reject it
      every run and silently disable filtering forever). It gets the `tmp-paths.md`
      guard instead: reject a parent-symlinked path or a non-regular file.
- [ ] Constants fixed here, not left to implementation: field cap **200 chars**, truncation
      marker `…[truncated]`, entry ceiling **200**, glob length cap **200 chars**, globs
      per entry **20**.
- [ ] `chmod` to the recorded mode for a new helper (0500 family, matching siblings) — not 0700.
- [ ] `prove -r t/` green.

### Step 4: Content
- [ ] Add `## Index Entry` (`**Summary**`, `**Applies-to**`, `**Applies-when**`) to the
      11 convention files and the glossary.
- [ ] **`Applies-to` wherever the convention is path-shaped**, authored to the
      **superset test**: *the glob must match every file in which this convention could
      be violated; if you cannot state such a glob, omit the field.* A narrow-but-plausible
      glob is the failure mode with no detector.
      - `perl.md` → `.cwf/**` — **not** `.cwf/**/*.pm`. Its stated scope is every Perl
        file under `.cwf/`, and the command-helpers are extensionless.
      - `git-path-output.md` → `.cwf/**, scripts/**` — git path handling also occurs in
        `scripts/install.bash`, so pinning it to the Perl surface alone would hide it.
      - `commit-messages.md` → **no glob**; it binds the commit, not a file.
      Omitting the field costs only that the semantic check does the work; a wrong glob
      hides the convention silently and permanently.
- [ ] **`Applies-when` must be a real condition wherever the convention has a trigger** —
      `git-path-output` when a change invokes git for paths; `perl.md` when a change
      touches a `.cwf/` Perl file. **AC4.3 depends on this field.** A lazy `always` on
      every entry reproduces the exact noise problem the design exists to prevent, and
      would make reviews worse than today.
- [ ] Write the four `.cwf/docs/abstractions/*.md`, the one
      `.cwf/docs/system-metaphors/*.md`, and `.cwf/docs/skills/alignment-review.md`.
      Each abstraction and metaphor file gets its **own** `Applies-to`/`Applies-when` —
      e.g. the template-pool abstraction applies to changes touching
      `.cwf/templates/**`, the wf-phase abstraction to `.claude/skills/cwf-*/**`. This is
      what the per-file split buys; a shared condition would waste it.
- [ ] `alignment-review.md` must document, for a **consumer** rather than for us:
      - where to record their own four classes (`<project-docs-path>/conventions/` etc.)
        and how to change the root via `alignment.project-docs-path`;
      - **how to adapt a shipped convention** — record a variant in the project location;
        do **not** edit the `.cwf/docs/conventions/` copy, which is now hash-recorded and
        will report a persistent `cwf-manage validate` sha256 violation. Undocumented,
        that behaviour change reads as a regression.

### Step 5: Wiring
- [ ] `alignment-review.md` carries the consumption rule; both agent definitions gain the
      input and a pointer, not a copy.
- [ ] Trust-boundary statement into `cwf-agent-shared-rules.md`.
- [ ] `plan-review.md` § 0 (two → three) + misalignment prompt template.
- [ ] `cwf-implementation-exec/SKILL.md` Prep branch + MAP line 97. Write the **full
      exit-code-then-count branch table**, matching the best-practice precedent at
      lines 84-88 — the previous draft gave one sentence where the sibling has a table.
      The resolver runs **after** `security-review-changeset`, taking its `<abs-path>` as
      `--changeset`; on the over-cap branch it takes the **docs** `.out`, so the filter
      matches what is actually reviewed. On the empty-changeset and error branches no
      reviewer launches, so no resolver run is needed.
- [ ] **Do not copy best-practice's "count 0 → no findings, no agent" branch.** Zero
      entries means no convention glob matched, not that there is nothing to review — the
      misalignment lens also checks reuse, overlap and unused abstractions, none of which
      depend on the set. Suppressing it would be strictly worse than today's behaviour,
      where the reviewer always runs. **Launch the reviewer with the empty set**; record
      `error` only on resolver exit 1.
- [ ] `t/exec-changeset-reviewers.t` assertions.
- [ ] Demote `CLAUDE.md` § Conventions.
- [ ] Keep the `--help` `desc` strings and `alignment-review.md` in agreement — the
      contract now lives in the option spec, the doc, and the file header; drift between
      them is the predictable failure.

### Step 6: Integrity
- [ ] Per-file `git log` verification before refresh, per `hash-updates.md`.
- [ ] **Record** (12 files): `alignment-resolve`, the 6 `.cwf/docs/conventions/*.md`, the
      4 `.cwf/docs/abstractions/*.md`, the 1 `.cwf/docs/system-metaphors/*.md`, **and
      `.cwf/docs/glossary.md`** — the last because the resolver emits it as
      `provenance: cwf`, which the design defines as "location plus hash-tracking";
      omitting it would falsify that definition. Note the per-file split raises the
      recorded count (a directory of four beats one file of four sections), which is a
      real cost of D5 and is accepted for the applicability discrimination it buys.
- [ ] **Refresh**: the 2 agent definitions and `cwf-agent-shared-rules.md` (already recorded).
- [ ] `.cwf/lib/CWF/Common.pm` is recorded and **is** modified by Step 3 — refresh it.
      Check whether `.cwf/lib/CWF/Validate/Config.pm` and
      `.cwf/templates/cwf-project.json.template` are recorded; refresh if so.
- [ ] **Carry the tamper-evidence change into `h-rollout.md`** as an upgrade note for
      existing installs: six previously-editable shipped convention docs become
      hash-recorded, and a user who has already edited one will see a sha256 violation on
      first `validate` after upgrading. Per the standing rule that is surfaced, never
      smoothed — so it must be *announced*, not discovered.
      (`cwf-check-tree-symlinks`, `cwf-manage` and `install-manifest.json` are **not**
      touched, per DV2/DV3.)
- [ ] `cwf-manage validate` clean. Permission violation → `fix-security` on sight; sha256
      violation → surface, never smooth.

### Step 7: Validation
- [ ] `prove -r t/` green.
- [ ] `alignment-resolve --task-num=237 --phase=plan` (no `--changeset`) against this
      repo: **17 entries** — 6 `.cwf/docs/conventions` + 5 `docs/conventions` +
      4 `.cwf/docs/abstractions` + 1 `.cwf/docs/system-metaphors` + 1 glossary.
      `provenance: cwf` for the `.cwf/docs/` roots, `project` for `docs/conventions/`,
      and **`dropped: 0`, `defects: 0`, `filtered: 0`**.
- [ ] Re-run with `--changeset` against this task's own changeset. **Record the
      `filtered:` set and justify each withheld entry. `filtered: 0` is an acceptable and
      likely-correct outcome here** — this changeset touches `.cwf/**`, `docs/**`,
      `.claude/**`, `t/` and `CLAUDE.md`, so honest globs may well filter nothing, and it
      is **not** evidence against AC4.3. Do not narrow the globs to manufacture a non-zero
      count; that is precisely the mis-scoping the fail-open rules exist to bound.
      Filtering evidence proper comes from the synthetic single-file fixtures in Step 2.
- [ ] Seed case: `subagent-tool-selection.md` appears in the derived set — it is absent
      from today's `CLAUDE.md` enumeration (AC4.2).

## Code Changes

### Before — `cwf-misalignment-reviewer-changeset.md:27`
```markdown
2. Grep the codebase for existing libraries, modules, utilities, conventions, and
   abstractions relevant to what the changeset adds.
```

### After
```markdown
2. Read {alignment_set_file} and follow the consumption rule in
   `.cwf/docs/skills/alignment-review.md`. Grep is for finding existing libraries,
   modules and utilities to *reuse* — never for discovering which conventions exist.
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

The likely deferral candidate is Step 4's field content — both `Applies-to` and
`Applies-when`. Without real conditions and correct globs the feature makes reviews
noisier rather than better, and AC4.3 fails. It is not optional and cannot be "filled in
later": every other part of this task is machinery whose entire value depends on those
two fields being right.

The second candidate is the D9 fail-open rules in Step 3. They are individually trivial
and collectively the difference between a mis-scoped glob being **visible** and a
mis-scoped glob **silently disabling a convention forever**. Each has a test in Step 2;
none may be dropped as an edge case.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 237
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed as planned in `f`: 41 files changed, +4,972/−79. `alignment-resolve` (~670 lines),
`path_contained` in `CWF::Common`, `has_section` in `CWF::MarkdownParser`, the three doc
classes, `alignment-review.md`, and the two misalignment agent rewrites.

Rewritten three times behind `c`'s revisions. Two library additions were **not** in the
original plan and emerged during exec: `has_section` (needed because `find_field_line`
returns `()` for "no section", "no key" and "unopenable" alike) and the `-e || -l` admission
of dangling symlinks. Seven review defects were fixed in-task; all are recorded as DV9–DV15.

## Lessons Learned
- **An existing helper returning `()` for several distinct conditions is a design smell
  the plan should catch.** Collapsing "no section", "no key" and "unopenable" into one
  empty return is what let unindexed files become entries of `unstated` fields.
- **Plan the disposition vocabulary, not just the happy path.** `dropped` / `skipped` /
  `filtered` / `defects` as *separate* counted outcomes is what makes the header
  diagnosable; collapsing any two of them hides a distinct failure (a dangling symlink
  reported as a containment breach was exactly that).
- **Bound the optional stage, never the mandatory one.** The entry ceiling was written to
  bound listing when it should have bounded filtering.
- **`sort NAME(...)` parses as `sort SUBNAME LIST`.** Caught by tests on first run; a
  reminder that Perl call-site parens are load-bearing, not decoration.
