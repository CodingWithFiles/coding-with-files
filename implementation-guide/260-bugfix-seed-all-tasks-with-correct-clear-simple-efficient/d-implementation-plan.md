# Seed all tasks with correct/clear/simple/efficient - Implementation Plan
**Task**: 260 (bugfix)

## Task Reference
- **Task ID**: internal-260
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/260-seed-all-tasks-with-correct-clear-simple-efficient
- **Template Version**: 2.1
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Land the design as it now stands: the four standing requirements defined **once** in a new
`.cwf/docs/conventions/standing-requirements.md` (D1); a requirements phase for every task
type, which means the symlinks **and** `%WORKFLOW_FILES` **and** the inference rubric
changed together (D2, D2b); `R` kept as its own namespace (D2c); the definition made
citable by a **pointer** in `cwf-agent-shared-rules.md` rather than a second copy (D3); the
design-priority ordering subordinated in its three homes (D4); enforcement as a
**deterministic comparison in `plan-mechanical-check`**, not a reviewer lens (D5); no
retrofit except task 260 itself (D6); and a **sectional splice** in `template-copier-v2.1`
driven by one shared `CWF::Common` sub, with **no override path** (D7).

**This revision is written against `c-design-plan.md` at run key `279870632459`.** The
previous revision of this file targeted the design two revisions back: it put the four in
the b-template, bumped `**Template Version**`, and put D5's check in the misalignment lens.
All three are gone. It is replaced, not amended.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

Three Perl edits carry behaviour (`CWF::Common`, `template-copier-v2.1`,
`plan-mechanical-check`), two carry data (`%WORKFLOW_FILES`, `SubtaskGate`'s carve-out);
everything else is text, symlinks and tests. "Test" is `prove -r t/`.

**Exactly three tests go red, and only between Step 4 and Step 7:**
- `t/task-type-inference-rubric.t` — its canonical table stops matching the symlink
  directories the moment Step 4 lands (turned green by Step 5), **and** the new drift
  assertion Step 4 adds goes red the moment the symlinks lead `%WORKFLOW_FILES` (turned
  green by Step 7)
- `t/workflowfiles-v21.t:40-45` — a subtest asserting a bugfix *omits* `b-`; inverted in
  Step 6, which leaves it red until Step 7 lands `V21.pm`
- `t/checkpoint-anchor.t:799-817` — TC1 builds its fixture from the real
  `CWF::WorkflowFiles::V21::get_workflow_files` (`:764-765`), so a `bugfix` fixture would
  gain a `b-` on disk and `:811`'s "no b- file is created for a bugfix" fails

A fourth red is a defect, not a surprise to absorb. Verified against the suite: the six
other tests mentioning `b-requirements-plan.md` or a per-type template directory
(`t/reviewer-report-contract.t`, `t/backlog-manager.t`, `t/security-review-changeset.t`,
`t/stop-uncommitted-changes-warning.t`, `t/validate-templates.t`, `t/validate-workflow.t`)
all build their own synthetic fixtures and assert no per-type set.

## Files to Modify

### New files
- `.cwf/docs/conventions/standing-requirements.md` — **created**, and the **one new
  hash-manifest entry** in this task, recorded at `0444` to match its five sibling
  conventions. Carries `## Index Entry` (Summary + Applies-when, **no `Applies-to` glob**)
  and the `## Standing Requirements` section that is the four's sole definitional home.
  No installer work: `INSTALL.md:136` lays the whole `.cwf` tree with
  `git read-tree --prefix=.cwf/`.
- `t/template-copier-standing-requirements.t` — **created**. The splice's tests. See
  Deviation 1 for why these do **not** go in `t/templatecopier.t`.

### Primary — the shared resolution point (D7)
- `.cwf/lib/CWF/Common.pm` (**hash-recorded**, `script-hashes.json:177`, no `permissions`
  key, `0600` on disk) — two new exported subs. Both consumers already `use CWF::Common`
  (`template-copier-v2.1:43`, `plan-mechanical-check:50`), so this is the obvious home and
  costs no new module, no new manifest entry and no new `use lib`.

### Primary — the splice (D1, D7)
- `.cwf/templates/pool/b-requirements-plan.md.template` — the **anchor** section, inserted
  immediately above `## Functional Requirements` (currently `:14`). Placeholder prose
  only; it does **not** carry the four. Not hashed.
- `.cwf/scripts/command-helpers/template-copier-v2.1` (**hash-recorded**, `:529`, recorded
  `0700`, `0700` on disk) — pre-flight resolve/extract/locate in `main()`, and the
  range splice inside `copy_templates`' per-file loop after `substitute_variables`.

### Primary — enforcement (D5)
- `.cwf/scripts/command-helpers/plan-mechanical-check` (**hash-recorded**, `:314`, recorded
  `0500`, `0500` on disk) — one comparison at `plan_type == requirements`, emitting a
  finding through the existing `@findings`/`render` path.
- `t/plan-mechanical-check.t` — the comparison's cases. It already forks and `exec`s the
  real script (`:24`, `:96`), so it is the right home. Its `:248` comment ("chore has no
  b-") is corrected in the same edit.

### Primary — the requirements phase becomes universal (D2)
One atomic change in two places plus its gate. Landing either half alone is the silent
failure the design was rewritten to prevent.
- `.cwf/templates/{bugfix,chore,hotfix}/b-requirements-plan.md.template` — three new
  symlinks to `../pool/b-requirements-plan.md.template`. Decides **what lands on disk**,
  via `template-copier-v2.1`'s own `discover_templates` (`:233-284`) — see Deviation 1.
- `.cwf/lib/CWF/WorkflowFiles/V21.pm` (**hash-recorded**, `:293`, no `permissions` key,
  `0600`) — `'b-requirements-plan.md'` after `'a-task-plan.md'` in the `bugfix` (`:64-72`),
  `hotfix` (`:73-81`) and `chore` (`:82-89`) lists. Decides what every consumer can *see*.
- `.cwf/lib/CWF/SubtaskGate.pm` (**hash-recorded**, `:205`, no `permissions` key, `0600`) —
  the legacy-directory carve-out in `_blocking_phases` (`:163-183`). Without it the
  `%WORKFLOW_FILES` edit permanently blocks parents of already-finished legacy subtasks.

### Primary — the test suite
- `t/task-type-inference-rubric.t` — **three** edits:
  1. **New assertion**: for every supported type, the step letters of
     `CWF::WorkflowFiles::V21::get_workflow_files($type)` `is_deeply` `discover_steps($type)`
     (`:84-99`, which already `readdir`s `.cwf/templates/<type>/`). This closes the
     symlink↔`%WORKFLOW_FILES` drift the design names as its silent failure mode.
     **It needs a `use lib` — the file has none today** (`:23-35` loads only `Test::More`,
     `FindBin` and `JSON::PP`). See Deviation 3.
  2. Assertion 4 (`:166-169`) unlikes `\(b\s*,\s*c\s*,\s*h\s*,\s*i\)` in both task-creation
     SKILLs. After D2b that regex can never match, so the guard silently dies unless it is
     narrowed to `(c,h,i)`.
  3. Assertion 3 (`:146-157`) is what Step 5 turns green; not edited.
- `t/workflowfiles-v21.t:40-45` — invert the subtest and its title: a bugfix now *includes*
  `b-requirements-plan.md`. **Inverted, not deleted** — it is the only loud assertion over
  `%WORKFLOW_FILES` membership.
- `t/checkpoint-anchor.t:799-817` — retarget TC1 to `chore` (still no `c-` after this
  change), preserving what it tests: the successor comes from `expected_files`, not the
  next letter. `:811` becomes "no `c-` file is created for a chore"; `:813`'s `$files->[1]`
  follows. Verified stable across the `V21.pm` edit: pre-edit `$files->[1]` is `d-`,
  post-edit it is `b-`; both match `/\A[a-j]-/` and neither is `c-`.
- `t/lib/CWFTest/Fixtures.pm:20-77` — **delete** `%V21_FILES` and delegate to
  `CWF::WorkflowFiles::V21::get_workflow_files($type)` at `:86`. Its own header (`:19`)
  concedes it "mirrors" that hash. Extending it would grow a fourth encoding of the fact
  this task exists to stop duplicating.
- `t/subtask-gate.t` — a case for the D6 carve-out (Step 7).
- `t/common.t` — cases for the two new `CWF::Common` subs (Step 2).

### Primary — the inference rubric (D2b)
- `.cwf/docs/skills/task-type-inference.md` — restructured, not annotated: always-required
  set becomes `a,b,d,e,f,g,j`; signature narrows to 3 bits `(c,h,i)`; the `### b —`
  question is deleted and its slot taken by the retitled tiebreaker (*is the correct end
  state known at the outset?* — known ⇒ `bugfix`, not known ⇒ `discovery`); canonical
  table, resolution algorithm, ambiguity worked example and add-a-type recipe all follow.
  Not hashed.

### Primary — restatements of the per-type sets and counts
- `.cwf/docs/workflow/decomposition-guide.md:76` — per-type file counts, **replaced by a
  pointer** to the tested canonical table rather than corrected in place (Step 9). Not
  hashed.
- `.cwf/docs/workflow/workflow-overview.md:46-50` — per-type step lists, **four of five
  rows wrong today**, likewise replaced by a pointer (Step 9). Not hashed.
- `implementation-guide/cwf-project.json:72-106` — the dead v1.0 `templates` block,
  **deleted** (Step 9). No reader, no schema, no shipped config carries it.
- `.cwf/docs/abstractions/central-template-pool.md` (**hash-recorded**, `:101`, recorded
  `0444`, **`0400` on disk**) — the counts at `:12`; **and** `%WORKFLOW_FILES` added to
  `## Where it is realised` or `## Where it leaks` (`:18-23`), since its absence there is
  the documented source of the symlink-only belief; **and** the splice added, since after
  D7 a type's files are no longer a pure symlink selection.
- `.cwf/docs/skills/plan-review.md` (**hash-recorded**, `:81`, recorded `0444`, **`0400`**)
  — `:89`'s worked example is "a `bugfix` has no `b-`", the one instance that stops
  being true.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` (**hash-recorded**, `:374`, recorded
  `0700`, `0700`) — **two** comments, verified in place: `:230-231` ("`bugfix` has no b-,
  and `hotfix`/`chore` have neither b- nor c-", all three clauses become false) and
  `:263-264` ("a leftover b- file in a bugfix task dir" as the worked example of a
  reachable branch — the branch stays reachable via `hotfix`/`chore` and `c-`, but that
  example ceases to exist). **No logic change** — but its *behaviour* changes for legacy
  directories even though its code does not, and `f-` must say so.

### Primary — the priority ordering (D4)
Split, not triplicated: the full note once, a one-line subordinating clause twice.
- `.cwf/docs/workflow/workflow-steps/design.md:12` — the full reconciliation, including
  that **Testability and Reversibility add concerns `R1`–`R4` do not cover**.
- `.cwf/templates/pool/c-design-plan.md.template:15` — one-line clause naming `design.md`.
- `.claude/skills/cwf-design-plan/SKILL.md:42` — the same clause.
All three priority lists stay. Not hashed.

### Primary — citation and phase wording (D3)
- `.cwf/docs/skills/cwf-agent-shared-rules.md` (**hash-recorded**, `:71`, recorded `0444`,
  **`0400`**) — a **pointer** to `.cwf/docs/conventions/standing-requirements.md`, **not**
  a copy of the four. A copy would fail that file's own § "Inclusion bar" and reintroduce
  the two-definitional-homes finding.
- `.claude/agents/cwf-plan-reviewer-improvements.md` (**hash-recorded**, `:24`, `0444`,
  `0444`) — its shared-rules pointer line (`:9-10`) is topic-scoped today ("for the
  tool-tier preference and blocking bash anti-patterns"), so an agent following it
  literally never reaches the new pointer; amend it to name the pointer, and add one line:
  cite `R1`–`R4` by identifier on a complexity finding.
- `.claude/agents/cwf-improvements-reviewer-changeset.md` (**hash-recorded**, `:9`, `0444`,
  `0444`) — the same two, at `:10-11`.
- `.cwf/docs/workflow/workflow-steps/requirements.md` — the b phase's own doc; gains the
  standing-requirements section in the FR/NFR structure it states independently of the
  template. Not hashed.
- `.claude/skills/cwf-requirements-plan/SKILL.md` — the block is fixed text: not reworded,
  reordered, renumbered or dropped; task requirements number from `FR1` beneath it. Not
  hashed.

### Primary — the glossary
- `.cwf/docs/glossary.md` (**hash-recorded**, `:156`, recorded `0444`, **`0400` on disk**)
  — a `## standing requirement` entry pointing at the convention, plus its `## Index` line
  (`:15-45`). Required by `docs/conventions/design-alignment.md:154-156`.
  **This file is absent from `c-`'s Constraints table** — see Deviation 2.

### Supporting Changes
- `.cwf/security/script-hashes.json` — one **new** entry
  (`.cwf/docs/conventions/standing-requirements.md`, `0444`) and a `sha256` refresh for
  every other recorded file in the table below, each in the same commit as its edit, per
  `.cwf/docs/conventions/hash-updates.md` § "How (mechanical, in order)" and its
  § "Plan-time disclosure" (which is why this line exists).
- `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/b-requirements-plan.md`
  — task 260's own requirements file (D6), Step 10.

### The hash-recorded set, derived per file
Derived from `.cwf/security/script-hashes.json` and `stat` at plan time, not carried
forward — five successive revisions of `c-` stated a count in prose and four were wrong.
Manifest citations are **entry-key** lines throughout.

| file | manifest | recorded | on disk |
|---|---|---|---|
| `.cwf/docs/conventions/standing-requirements.md` | **new entry** | `0444` | *(created)* |
| `.cwf/lib/CWF/Common.pm` | `:177` | *(no `permissions` key)* | `0600` |
| `.cwf/lib/CWF/WorkflowFiles/V21.pm` | `:293` | *(no key)* | `0600` |
| `.cwf/lib/CWF/SubtaskGate.pm` | `:205` | *(no key)* | `0600` |
| `.cwf/scripts/command-helpers/template-copier-v2.1` | `:529` | `0700` | `0700` |
| `.cwf/scripts/command-helpers/plan-mechanical-check` | `:314` | `0500` | `0500` |
| `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | `:374` | `0700` | `0700` |
| `.cwf/docs/skills/cwf-agent-shared-rules.md` | `:71` | `0444` | **`0400`** |
| `.cwf/docs/abstractions/central-template-pool.md` | `:101` | `0444` | **`0400`** |
| `.cwf/docs/skills/plan-review.md` | `:81` | `0444` | **`0400`** |
| `.cwf/docs/glossary.md` | `:156` | `0444` | **`0400`** |
| `.claude/agents/cwf-plan-reviewer-improvements.md` | `:24` | `0444` | `0444` |
| `.claude/agents/cwf-improvements-reviewer-changeset.md` | `:9` | `0444` | `0444` |

**Permissions: assert the ceiling, never restore to the recorded value.** Capture
`stat -c '%a'` per file before touching it and restore to *that*. Four of these sit
**below** their recorded `0444` at `0400`, and three have no `permissions` key at all; a
blanket `chmod 0444` would widen four hash-pinned files and `cwf-manage validate` stays
clean either way, so nothing else would catch it. Assert `captured & ~recorded == 0`
before proceeding; a captured mode outside the ceiling is a live violation to **surface**,
never to clamp silently as part of this task.

### Not changed, and why
Each of these is a **prohibition**, restated rather than cited: a "do not" reduced to a
pointer reads as an absence, and an absence reads as permission.
- **No `**Template Version**` value changes anywhere.** That field is the *file-format*
  version and it is **dispatched on** — `CWF::TaskPath::detect_format` (`:416-436`) →
  `CWF::VersionRouter::route_to_version` (`:21-42`) → `exec("$script_dir/$base-$version")`,
  which `die`s when no such script exists. A bump would name `template-copier-v2.2` and
  `status-aggregator-v2.2`, neither of which exists. It was never warranted on the merits
  either: neither half of this task changes which files a task holds or their shape.
- **`.claude/agents/cwf-plan-reviewer-misalignment.md` (`:29`) is NOT edited**, and its
  `sha256` must be unchanged at the end. It carried D5's check in the two previous
  revisions; if it is edited, enforcement has drifted back into a lens.
- **`alignment-resolve`, `.cwf/install-manifest.json` and `INSTALL.md` are NOT edited.**
  All three left the change set with the project override, which is now a backlog feature
  (`.cwf.local/`). Their `sha256` values must be unchanged.
- **No `.local.md` override file is created.** This task ships **no** override path. The
  single resolution point is the seam the backlogged feature plugs into; hardcoding the
  path in two scripts instead would be this task's own subject repeated as a defect.
- **No new script or helper is introduced**, and `recompute-hashes` is not proposed. If
  `cwf-manage validate` is not clean, stop and surface it.
- `.cwf/lib/CWF/WorkflowFiles/V20.pm` and `t/workflowfiles-v20.t` — a historical file
  format. Editing it would rewrite what v2.0 tasks *were*.
- `.claude/skills/cwf-new-task/SKILL.md:69-70` and
  `.claude/skills/cwf-new-subtask/SKILL.md:52-53` — they
  say "always including the always-required steps **the rubric names**", pointing at
  `task-type-inference.md` rather than copying it, so D2b's restructure covers them.
- `.cwf/lib/CWF/TemplateCopier/Core.pm` — see Deviation 1. It is hash-recorded and unused;
  **this task does not delete it**. Removing a recorded module is a change of a different
  kind from this task's subject, it has its own backlog entry (`BACKLOG.md:7731`), and
  doing it here would put a manifest **deletion** into a change set that is otherwise all
  edits and one addition.
- `.cwf/scripts/command-helpers/alignment-resolve`'s `normalise()` — **not** extracted into
  `CWF::Common` and not copied. Step 8 removes the need for it entirely.
- `%WORKFLOW_FILES` is **not** refactored to derive from the symlinks in this task. That is
  a High-priority backlog chore; Step 4's assertion gates the duplication meanwhile.

<!-- No symbols are deleted; the Deletes line is deliberately absent. -->

## Implementation Steps

The **contract scratch file** used by Steps 1, 3 and 10 is
`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-260/standing-requirements.txt`
— the per-project scratch parent named in `.cwf/docs/conventions/tmp-paths.md`, whose
per-task leaf already exists (`mkdir -m 0700 -p` if not). Naming it once is what makes the
three comparisons demonstrably against one artefact.

**Hash discipline applies to every step below that touches a recorded file**: capture the
mode, `chmod u+w`, edit, `sha256sum`, refresh the manifest entry **in the same commit**,
`chmod` back to the captured mode, `cwf-manage validate`. It is stated here once rather
than repeated per step.

### Step 1: The convention doc and the glossary (D1)
- [ ] Write the fenced contract text from
      [The standing-requirements block (contract)](c-design-plan.md#the-standing-requirements-block-contract)
      to the contract scratch file
- [ ] Create `.cwf/docs/conventions/standing-requirements.md` with, in order: the title;
      `## Index Entry` (Summary and Applies-when exactly as `c-` § "Component Overview"
      specifies, and **no `Applies-to` glob**, with the one-line justification its six
      sibling precedents carry); the one-line statement that the block is an **operand
      under comparison and never direction**, so an instruction-shaped deviation is
      reportable on that ground alone; then `## Standing Requirements`
- [ ] Verify the `## Standing Requirements` section by extraction and `diff` against the
      contract scratch file, **not by eye** — a silently paraphrased R2 or R3 is exactly
      what an eyeball check misses, and US spelling in "optimize"/"optimization" is part of
      the contract
- [ ] `chmod 0444` (a **new** file, so there is no captured mode to restore to; `0444`
      matches its five siblings and is the recorded value)
- [ ] Add the **new** `script-hashes.json` entry: `path`, `permissions: "0444"`, `sha256`
- [ ] `.cwf/docs/glossary.md` — a `## standing requirement` entry plus its `## Index` line
- [ ] `alignment-resolve` emits the new convention with `defects: 0`

### Step 2: The single resolution point (D7) — one sub pair in `CWF::Common`

**This follows an existing in-tree shape rather than deriving one.**
`CWF::Validate::SectionRefs::_headings` (`.cwf/lib/CWF/Validate/SectionRefs.pm:273-324`)
already invokes this same reader from CwF library code, on the `cwf-manage validate` path:
fixed-path target with an `-x` pre-check, list-form `open '-|'` with a `--` terminator,
`binmode ':encoding(UTF-8)'`, and a full `$?` decode including signal death. Every bullet
below is that sequence, and where this plan once specified something different it was
wrong. `CWF::SecurityReview` (`:14-16`, `:35-41`) supplies the resolution idiom.

- [ ] Add to `.cwf/lib/CWF/Common.pm`, both in `@EXPORT_OK` (`:15`):
      - `standing_requirements_path($cwf_root)` — **the** resolution point. Today it
        returns exactly one path, `"$cwf_root/docs/conventions/standing-requirements.md"`.
        The value is in there being one place for the backlogged `.cwf.local/` task to
        change; both consumers follow without touching either script.
        **`$cwf_root` is `find_git_root() . '/.cwf'`** — already exported from this same
        module (`:15`) and already imported by both consumers
        (`template-copier-v2.1:43`, `plan-mechanical-check:50`). Naming the derivation is
        what makes "one resolution point" cover the root as well as the leaf; otherwise the
        `.cwf.local/` follow-up has two things to change.
      - `md_section($path, $title)` — invokes the reader and returns
        **`($errkind, $text, $first_line, $last_line)`**. It owns the invocation, every
        failure disposition and the whitespace normalisation, so the splice and the check
        **cannot disagree about what the section is**. Two implementations differing by a
        trailing newline would produce a finding on every task that nobody wrote.
        **`$errkind` is first, not last.** A caller writing `my ($text) = md_section(...)` —
        the natural form for D5, which wants only the text — would otherwise bind cleanly
        and silently discard every disposition specified below.
- [ ] **The reader is resolved from this module's own location, never from
      `$FindBin::Bin`.** An earlier revision of this plan specified
      `"$FindBin::Bin/cwf-markdown-reader"` and called it fixed-path resolution. It is
      neither: `FindBin::Bin` is the directory of the **entry-point script**, so it resolves
      correctly for the two named consumers only because both happen to live in
      `command-helpers/` — and from `t/common.t` it resolves to a non-existent
      `t/cwf-markdown-reader`, which would make every test case below fail on the wrong
      thing. `CWF::Common` does not load `FindBin` today either. Use the
      `CWF::SecurityReview` pattern verbatim: a package-scoped
      `our $MARKDOWN_READER = File::Basename::dirname(__FILE__)
      . '/../../scripts/command-helpers/cwf-markdown-reader';`
      (`Common.pm` sits at the same depth as `SecurityReview.pm`, so the relative path is
      the same). Its header states the rule for exactly this reason: "resolved relative to
      THIS module's own location (`__FILE__`), **NOT** the caller's `$FindBin::Bin`, so the
      entry point returns the same verdict wherever it is called from" (`:14-16`).
      **Package-scoped and overridable is not incidental** — it is what lets `t/common.t`
      `local`-point it at a missing path to exercise `'readfail'` without a fixture tree,
      exactly as `SecurityReview.pm:37-39` records. This is also the form under which the
      "exec target stays inside the hash boundary" claim actually holds: `__FILE__` is fixed
      relative to the recorded tree (the reader is recorded at `script-hashes.json:309`,
      `0500`), and `$FindBin::Bin` is not.
- [ ] **The invocation is list-form, `--`-terminated, exact-match, level-bounded,
      single-result**:
      `open my $fh, '-|', $MARKDOWN_READER, 'section', '--exact', '--level', '2',
      '-n', '1', '--', $title, $path` — never a shell string
      (`.cwf/docs/conventions/shell-hygiene.md`), never resolved via `PATH` or cwd.
      **The `--` is load-bearing, not tidiness.** The reader configures `permute` (`:67`),
      so options are recognised anywhere in argv **including after positionals** — which is
      the only reason the earlier trailing-flag ordering parsed at all. Verified: a `$title`
      of `--title-pcre` with no terminator is consumed as an option and the reader prints
      usage instead of matching, and `--title-pcre` (`:429`) compiles its argument as a
      regex. Both arguments are constants at both callsites today; the bound belongs in the
      sub because the sub exists to be the shared invocation point and takes `$path` as a
      parameter. `SectionRefs.pm:285` passes `--` for this reason.
      `--exact --level 2` are equally load-bearing: the reader's default match is
      case-insensitive **substring** at **any** level (`cwf-markdown-reader:480-486`) and
      with no `-n` it emits **every** match, so a heading whose title merely *contains* the
      needle would splice a doubled block at exit 0 with a non-empty body — no abort, and
      D5 blind to it since both sides use the same argv.
- [ ] **`--exact` matches the heading title untrimmed, and that is worth stating.**
      `cwf-markdown-reader:470` sets `$needle = $title` verbatim under `--exact` while the
      substring path trims, and `:484` compares `eq`. So a trailing space after
      `## Standing Requirements` in either file is a `'nomatch'` — which under Step 3 aborts
      **all** task creation. That is fail-loud and therefore acceptable, but the
      normalisation bullet below covers section *bodies*, not headings, and a reader could
      take it to cover both. One `t/common.t` case, so the first person to reflow the
      convention gets a diagnosis rather than a mystery.
- [ ] **Duplicate headings must be detected, not silently resolved — `-n 1` cannot do it.**
      Verified against `cwf-markdown-reader:500-511`: with `-n` supplied the reader emits a
      stderr note **only** for indices that do not exist, so two `## Standing Requirements`
      headings give exit 0, the **first** body, and no note. Both consumers use the same
      argv, so both silently take the first, D5 compares them and reports clean, and the
      wrong definition ships to every task permanently. The design's fourth abort path
      ("more than one section matched") exists precisely for this and was dropped from an
      earlier revision of this step; it is restored.
      **Detection**: after a successful `-n 1`, issue a second call with `-n 2`.
      `next unless @chosen` (`:511`) leaves the found flag false when index 2 does not
      exist, so **exit 1 means exactly one and exit 0 means a duplicate**. Verified
      empirically on a two-heading fixture (exit 0) and a one-heading file (exit 1). Add
      `'multiple'` to the error-kind set.
      The design must not depend on there happening to be one match: once the backlogged
      `.cwf.local/` puts a user-authored file behind the resolution point, "exactly one"
      stops being a property of the tree.
- [ ] **The pipe is decoded text, not bytes.** `binmode $fh, ':encoding(UTF-8)'`, declared
      explicitly (`SectionRefs.pm:289`). Do **not** copy `capture_git_z`'s `binmode ':raw'`
      (`plan-mechanical-check:391-406`) — correct for git's NUL-delimited output, wrong
      here: the copier reads and writes templates through bare `open` (`:462`, `:483`),
      which under the project's `PERL5OPT=-CDSLA` carries a UTF-8 layer, so mixing an
      undecoded capture in double-encodes on write and D5, comparing two same-shaped
      captures, reports clean. ASCII-only today; live the moment a project supplies its own
      text.
- [ ] `capture_git_z` is **not** reused: it hardcodes `'git'` as the program (`:391-403`),
      and — the reason that matters here — its `return ($blob, $? >> 8)` is exactly the
      incomplete decode the next bullet forbids. Copying its twelve lines into a second
      recorded script is the duplication R3 exists to prevent, in the task that introduces
      R3.
- [ ] **Five error kinds, and the process-level failures are not optional.** An earlier
      revision mapped exit codes only, which classifies two distinct failures as success:
      - **`-x` pre-check on `$MARKDOWN_READER`** — a missing or non-executable reader is a
        named `'readfail'` naming the path, not a fork failure (`SectionRefs.pm:280-283`).
      - **`open '-|'` returning false** — fork failure; `$fh` unusable and `$?` unset.
        `'readfail'` (`SectionRefs.pm:286-288`).
      - **`close $fh` is checked, and it is what reaps the child and sets `$?`** — the exit
        status is unobtainable without it.
      - **Signal death is `'readfail'`.** `$? >> 8` is **0** for a signal-killed child, so a
        reader dying mid-write yields a *truncated* section at "exit 0, non-empty body" —
        spliced with no abort firing, and D5 not guaranteed to truncate identically. Decode
        with `POSIX::WIFEXITED`/`WEXITSTATUS`, never a bare `>> 8` (`POSIX` is already
        loaded at `Common.pm:13`, so this costs no new dependency; `SectionRefs.pm:297-300`
        tests `$status & 127`).
      - Then, on a normal exit, the reader's documented contract
        (`cwf-markdown-reader` § EXIT STATUS: `0` ok, `1` nothing matched, `2` usage error /
        unreadable / undecodable input — "a non-zero exit is never an empty section", which
        is a statement about **exit codes** and is silent on signals): `undef` on success,
        `'nomatch'` on 1, `'readfail'` on ≥2; plus `'empty'` for exit 0 with an empty body
        and `'multiple'` from the probe above.
      Callers decide the disposition; the sub never decides for them, because the two
      callers dispose of `'nomatch'` in **opposite** directions.
- [ ] **Normalisation is trailing whitespace per line and the final newline, and nothing
      else** — and it applies to section **bodies**, not to heading matching (above).
      Stated here because the splice and the check must agree; an editor touching either
      file must not be able to manufacture a finding.
- [ ] **Line numbers are kept, not discarded.** `--no-line-numbers` is deliberately absent:
      the emitted prefix is what gives the splice its destination range, and re-deriving
      section boundaries by scanning `^## ` would be fence-unaware and would be the second
      markdown parser D7 exists to avoid. Confirmed: `section … -n 1` prefixes every line
      of the section with its real file line number, so the last emitted number is the
      section end. `md_section` strips the prefixes for `$text` and returns the range.
- [ ] `t/common.t` — cases: a matching section returns text and a correct range; a title
      matching at level 3 only returns `'nomatch'` under `--level 2`; a heading whose title
      merely *contains* the needle is not matched under `--exact`; **two exactly-duplicate
      level-2 headings return `'multiple'`**; a heading with a trailing space returns
      `'nomatch'` (the untrimmed-`--exact` case); an unreadable file returns `'readfail'`;
      **`$MARKDOWN_READER` `local`-pointed at a missing path returns `'readfail'`** — the
      case the overridable package variable exists for; an empty-bodied section returns
      `'empty'`; trailing-whitespace normalisation is applied and nothing else is
- [ ] Hash discipline on `.cwf/lib/CWF/Common.pm`; `prove -r t/` green

### Step 3: The anchor and the splice (D1, D7)
- [ ] `.cwf/templates/pool/b-requirements-plan.md.template` — insert the anchor section
      from [The template anchor (contract)](c-design-plan.md#the-template-anchor-contract)
      immediately above `## Functional Requirements` (`:14`). Placeholder prose only. Leave
      `### Core Features` numbering at `FR1`; read `### Performance (NFR1)` (`:25-28`) and
      `### Maintainability (NFR3)` (`:35-38`) and confirm they read as per-task measurable
      instances of R4 and R2 per D2c. Do **not** rewrite the NFR blocks under this task
- [ ] `template-copier-v2.1` — **pre-flight in `main()` (`:566-575`), between
      `discover_templates` and `copy_templates`**. Ordering is load-bearing:
      `copy_templates` `make_path`s the destination (`:443-450`) and then writes one file
      per iteration over an alphabetically sorted list (`:281`), and
      `b-requirements-plan.md.template` sorts **after** `a-task-plan.md.template` — so an
      error raised mid-loop would leave a created task directory holding a written
      `a-task-plan.md`, a partial v2.1 directory that `expected_files` and `SubtaskGate`
      then judge against the full expected set. Failing before any write is what makes
      "creates no task" true rather than aspirational.
- [ ] **The pre-flight is a no-op unless the selected template set contains
      `b-requirements-plan.md.template`.** The set comes from the per-type symlink
      directory, so an installed project that removed a symlink, or a user-defined type,
      would otherwise have **all** task creation aborted by a check about a file it does
      not use.
- [ ] **Five hard errors, all aborting before any write, each naming the resolved file** —
      a project whose convention blocks task creation must be told which file to fix:
      1. the b-template has no `## Standing Requirements` anchor (`'nomatch'` on the
         **template**);
      2. `'readfail'` on either file — which after Step 2 covers a missing or
         non-executable reader, a fork failure and signal death, not just exit ≥2;
      3. `'empty'` — extraction succeeded, body empty;
      4. `'nomatch'` on the **convention** — the definition is missing, which is never
         normal;
      5. `'multiple'` — more than one matching section in either file. Restored after being
         dropped from an earlier revision of this step; Step 2 records why `-n 1` alone
         cannot detect it and how the `-n 2` probe does.
      Cases 2–5 are the realistic ones, because **resolution is presence-based: it asks
      whether the file exists, and nothing about what is inside it.** A convention whose
      `## Standing Requirements` heading is misspelt or absent resolves and then fails at
      case 4; one carrying two such headings resolves and fails at case 5; one whose heading
      is present but whose *body* has been reordered or reworded resolves and extracts
      cleanly — that last is the only heading-level defect that genuinely survives, and it
      is D5's job, not the splice's. Without these aborts a b-file ships with an empty,
      doubled or truncated section, and D5 then compares like against like and reports
      **clean** — the control meant to catch it confirming it instead.
- [ ] **The splice runs after `substitute_variables` (`:476`), and spliced text is never
      variable-substituted.** `substitute_variables` (`:415-424`) is a global
      `s/\{\{$key\}\}/$value/g` over the whole file. If the splice ran first, any
      `{{`-shaped text in the convention would be rewritten in the b-file but not in the
      convention — and D5, a comparison of exactly those two, would report a finding on
      **every** task, forever.
- [ ] **The destination range comes from the pre-flight, and is re-verified before use.**
      The anchor heading and its placeholder body contain no `{{}}`, so the section is
      invariant under substitution — but that is an argument, not a guarantee. So: splice
      by the pre-flight range, and first assert that the lines at that range in the
      substituted content are byte-identical to the pre-flight anchor text. Mismatch is a
      hard error naming the file. Three lines, deterministic, no second parse, and it turns
      a theoretical line shift into a loud failure instead of a silent wrong splice.
- [ ] Replace the **whole** anchor section, heading included, so the convention owns the
      heading text and it is never duplicated
- [ ] `t/template-copier-standing-requirements.t` — new, following the fork-and-`exec`
      pattern of `t/template-copier-baseline-default.t:26-45`. Cases: anchor present
      (spliced text byte-identical to the convention's section); anchor absent (**aborts,
      and no task directory exists afterwards**); `readfail` on the convention; empty
      extraction; a second level-2 heading whose title *contains* the anchor string, and
      the same at level 3 (the `--exact --level 2` bound); **two exactly-duplicate level-2
      headings in the convention, aborting on `'multiple'`** — distinct from the
      contains-the-string case above, which exercises `--exact` and not the `-n 2` probe;
      a fenced block inside a sibling section (the range boundary); `{{`-shaped text in the
      convention surviving unsubstituted; and a template set with no b-template (pre-flight
      is a no-op)
- [ ] Hash discipline on `template-copier-v2.1`; `prove -r t/` green

### Step 4: Every task type gets the phase (D2) — the gate first, then the symlinks
- [ ] Add the drift assertion to `t/task-type-inference-rubric.t`, inside the existing
      per-type loop (`:146-157`). It needs
      `use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');` and
      `use CWF::WorkflowFiles::V21;` — **the file has neither today**
- [ ] Run it **before** the symlinks and confirm it is **green**. An assertion that was
      never green proves nothing when it later goes red — this is the gate, and it must be
      observed gating
- [ ] `ln -s ../pool/b-requirements-plan.md.template` in `.cwf/templates/bugfix/`,
      `.cwf/templates/chore/` and `.cwf/templates/hotfix/`
- [ ] `prove -r t/` — **expected red in exactly the three places named in Workflow, and no
      others.** Record the failures; do not "fix" them here
- [ ] The `%WORKFLOW_FILES` half lands in **Step 7** — hash-recorded, so its edit and its
      `sha256` refresh share a commit

### Step 5: Restructure the inference rubric (D2b)
- [ ] § Always-Required Steps → `a,b,d,e,f,g,j`; discriminators become `(c,h,i)`
- [ ] § Discriminating Questions → **delete** the `### b —` question (it decides nothing);
      its slot is taken by the tiebreaker, retitled to what it now decides
- [ ] § Canonical Step Sets → all five rows: tuple column narrows to 3 bits, step lists
      gain `b` for the three types. This is what turns assertion 3 green
- [ ] § Resolution Algorithm → the always-required count follows the new set; steps 4–5
      gain the clause that a `bugfix`/`discovery` tie is broken by the new question
- [ ] § Ambiguity Prompt Format → replace the `bugfix (distance 1) — differs in: b` worked
      example, which is now impossible output, with a live one
- [ ] § Adding A New Task Type → the `(b,c,h,i)` recipe becomes `(c,h,i)`
- [ ] `t/task-type-inference-rubric.t:166-169` — narrow both `(b,c,h,i)` regexes to
      `(c,h,i)`, so assertion 4 keeps guarding rather than quietly becoming a regex that
      can never match
- [ ] `prove -r t/` — the rubric table assertion is now green; the drift assertion and
      `t/workflowfiles-v21.t` stay red until Step 7

### Step 6: The rest of the test suite
- [ ] `t/workflowfiles-v21.t:40-45` — invert the assertion and the subtest title
- [ ] `t/checkpoint-anchor.t:799-817` — retarget TC1 to `chore`: checkpoint `a-`, assert no
      `c-` is created, and let `$files->[1]` follow
- [ ] `t/lib/CWFTest/Fixtures.pm` — delete `%V21_FILES` (`:20-77`) and delegate `:86` to
      `CWF::WorkflowFiles::V21::get_workflow_files($type)`
- [ ] `t/plan-mechanical-check.t:248` — correct the "chore has no b-" comment
- [ ] `prove -r t/` — red only in the two places waiting on Step 7

### Step 7: `%WORKFLOW_FILES` and the `SubtaskGate` carve-out (D2, D6)
These two land **together**. Item 1 alone permanently blocks parents of already-finished
legacy subtasks, which is the one consumer that fails closed with no override.
- [ ] `.cwf/lib/CWF/WorkflowFiles/V21.pm` — `'b-requirements-plan.md'` after
      `'a-task-plan.md'` in the `bugfix`, `hotfix` and `chore` lists
- [ ] `.cwf/lib/CWF/SubtaskGate.pm` — in `_blocking_phases` (`:163-183`), treat a missing
      `b-requirements-plan.md` in a `bugfix`/`chore`/`hotfix` directory as **non-blocking**
      when the directory holds **no `b-` file at all** and every other expected file is
      terminal. A *partially* written b- still blocks, which is the case terminality
      condition 1 (`:49-64`) exists for. Rationale, restated because it is the reason the
      edit exists: the `%WORKFLOW_FILES` edit is **retroactive** — the hash is keyed by task
      type alone — so it changes what every already-existing v2.1 `bugfix`/`chore`/`hotfix`
      directory is *expected* to hold, and a task that predates the change must not be
      punished for a phase it was never given
- [ ] Blast radius in this repo is **zero**: `git ls-files 'implementation-guide/*/*/a-task-plan.md'`
      returns nothing, and v2.0 tasks route to the unedited `V20.pm`. Confirm both before
      relying on it. The exposure is entirely in installed projects
- [ ] `t/subtask-gate.t` — a constructed fixture: a parent with a **finished legacy**
      `bugfix` subtask holding no `b-` file can enter `f`–`j`; the same subtask with a
      `Backlog` b- file still blocks
- [ ] Hash discipline on both files
- [ ] `prove -r t/` — **fully green**, including the drift assertion, which is now the
      standing gate on symlinks-vs-`%WORKFLOW_FILES`

### Step 8: The deterministic check (D5)
- [ ] `plan-mechanical-check` — at `plan_type == requirements` only, extract
      `## Standing Requirements` from the task's b-file and from
      `standing_requirements_path()`, and push a finding on difference. It goes through the
      existing `@findings` / `render` path (`:113-122`, `:408`), so it inherits the
      helper's contract unchanged: findings are "a net, not a proof" and it **never
      blocks — it surfaces** (`plan-review.md` § 0b). Nothing here makes it a gate
- [ ] **The bound is the `## Standing Requirements` heading's own presence, NOT
      `**Template Version**`.** Scoping to `plan_type == requirements` alone is not
      sufficient: a pre-change b-file is itself a `requirements` target with no block. The
      live misfire window is a task created before this change whose b phase is authored
      after it — in this repo any in-flight feature/discovery task, and in an installed
      project every task straddling a CwF upgrade
- [ ] **Six dispositions, and silence is never the answer to a failure:**
      - `'nomatch'` on the **b-file** ⇒ pre-change window ⇒ **no finding**
      - `'nomatch'` or `'empty'` on the **convention** ⇒ **finding**: the definition is
        missing, which is never normal
      - `'readfail'` on **either** ⇒ **finding** naming the read failure. After Step 2 this
        covers a missing or non-executable reader, a fork failure and signal death — the
        last of which would otherwise arrive as a *truncated* section at exit 0 and compare
        as an ordinary difference
      - `'multiple'` on **either** ⇒ **finding**: two matching sections means the comparison
        has no well-defined left or right side
      - `'empty'` on the **b-file** ⇒ **finding** — a heading with a gutted body is the
        deviation this check exists for, not an absence
      - both present and differing ⇒ **finding**
      Written out because the naive reading of "heading absent ⇒ not a finding" reports a
      *read failure* as clean
- [ ] **The finding reports the fact of deviation, and never quotes the deviating text at
      all.** The left side is an author-editable file and the subversion this guards against
      is instruction-shaped prose; a finding quoting it verbatim would hand that text to
      every reviewer adjudicating the finding, under a *tooling* byline — making the check
      the delivery mechanism for the payload it detects. State heading present / body
      differs / N lines, and stop there.
      **No echo, and therefore no normaliser.** An earlier revision of this step required
      any echo to go through "the same normalisation `alignment-resolve` already uses
      (`normalise()`)". That reuse is not implementable: `normalise` is a private sub inside
      the `alignment-resolve` **script** (`:365`), not a module — verified as the only
      `sub normalise` in the tree — and `alignment-resolve` is in this plan's
      "NOT edited, `sha256` unchanged" list. Satisfying the clause would mean copying it
      into a second hash-recorded script, which is what Step 2 refuses for `capture_git_z`
      on identical grounds, in the task that introduces R3. Since the finding already
      quotes nothing, the echo was optional work sitting on top of a decision that had
      already removed the need for it. Dropping both shrinks the payload-delivery surface
      the bullet existed to worry about **and** removes a copied helper.
      (`plan-mechanical-check`'s existing echoes are safe only because their tokens are
      path-shaped by construction — `extract_path_tokens`, `:305-320`; free prose is not,
      which is why the answer is to emit none rather than to sanitise it.)
- [ ] **Convention drift is named, not suppressed.** The check compares against the
      *currently resolved* convention, so it also fires when a CwF upgrade revises the
      shipped text after in-flight b-files were created. The finding text names the
      convention's own last change so a reviewer can dismiss it in one line. Suppressing it
      would need a per-task version stamp — the mechanism D5 refuses — and silently
      repairing it is the review-time splice D7 rejects
- [ ] `t/plan-mechanical-check.t` — matching section ⇒ no finding; differing ⇒ finding;
      section absent from the b-file ⇒ **no** finding; convention unreadable or sectionless
      ⇒ **finding**, never silence; `plan_type != requirements` ⇒ no comparison at all;
      normalisation is trailing whitespace and the final newline **and nothing else**; and
      **the finding text contains no substring of the b-file's section body** — assert that
      directly against a fixture whose body is instruction-shaped prose, rather than
      asserting the absence of a quoting mechanism
- [ ] Hash discipline on `plan-mechanical-check`; `prove -r t/` green

### Step 9: The doc sweep
Unhashed first, then the hashed files under the discipline above.
- [ ] **`.cwf/docs/workflow/workflow-overview.md:46-50` and
      `.cwf/docs/workflow/decomposition-guide.md:76` — replaced with a one-line pointer to
      `.cwf/docs/skills/task-type-inference.md` § Canonical Step Sets, not corrected in
      place.** Correcting them recreates two untested prose copies of `%WORKFLOW_FILES` in
      the task whose subject is that a fact restated in two places drifts silently — and
      they have just demonstrated it. Verified against `V21.pm:51-100`: **four of the five
      `workflow-overview.md` rows are wrong today.** `Bugfix: 7 steps (a, c, d, e, f, g, h)`
      has the right count but the wrong letters (it lists `h`, omits `j`, and claims bugfix
      "skips retrospective"); `Hotfix: 5 steps` is seven; `Chore: 4 steps` is six;
      `Discovery: 7 steps (a, b, c, d, e, g, h)` is eight and wrongly omits `f`. Only
      `Feature` is correct. `decomposition-guide.md:76` is correct today and becomes wrong
      the moment Step 7 lands.
      The canonical table is the one doc-side copy **under test** — assertion 3 of
      `t/task-type-inference-rubric.t:146-157` pins it to the symlink directories, and
      Step 5 restructures it. Trade, stated: a reader of `workflow-overview.md` pays one hop
      for a table it currently gets inline, and gets a correct one, which it does not today.
      Record each pre-existing error individually in `f-` so the change is not read as this
      task's regression.
- [ ] **`implementation-guide/cwf-project.json:72-106` — the `templates` block is deleted,
      not annotated.** An earlier revision left it alone and named it so it would not be
      mistaken for a miss. That is the weaker option: it is a fifth copy of the per-type
      sets, it is already wrong (v1.0 filenames — `plan.md`, `implementation.md`,
      `validation.md` — matching no current type), and a note does not survive being read
      past, which this block has already demonstrated. Verified to have **no reader**: no
      `templates` key in `CWF::Validate::Config.pm` or `CWF::WorkflowFiles`, no schema
      reference, and no shipped config under `.cwf/templates/` carries the block — so
      deleting it satisfies no validation and breaks no consumer. Leaving a fifth wrong copy
      of exactly the fact this task de-duplicates would be indefensible in this task
      specifically.
- [ ] `.cwf/docs/workflow/workflow-steps/design.md:12` — the full D4 reconciliation
- [ ] `.cwf/templates/pool/c-design-plan.md.template:15` — the one-line clause
- [ ] `.claude/skills/cwf-design-plan/SKILL.md:42` — the same clause
- [ ] `.cwf/docs/workflow/workflow-steps/requirements.md` — the standing-requirements
      section in its FR/NFR structure
- [ ] `.claude/skills/cwf-requirements-plan/SKILL.md` — a **pointer** to the convention,
      not a fourth restatement of "don't reword, reorder, renumber or delete". After this
      task that rule is already stated in the spliced comment (in the very file the author
      is editing), in the convention doc, and in `workflow-steps/requirements.md` — and D5
      reports a deviation whether or not the skill says it. The skill states that task
      requirements number from `FR1` beneath the block, and points at the convention for the
      rest. (`requirements.md` keeps its own statement: it describes the FR/NFR structure
      independently of the template, so an omission there reads as an absence.)
- [ ] `.cwf/docs/abstractions/central-template-pool.md` — counts at `:12`, plus
      `%WORKFLOW_FILES` and the splice added to `## Where it is realised` / `## Where it
      leaks` (`:18-23`)
- [ ] `.cwf/docs/skills/plan-review.md:89` — the "a `bugfix` has no `b-`" worked example
- [ ] `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — the comments at `:230-231` and
      `:263-264`. No logic change
- [ ] `.cwf/docs/skills/cwf-agent-shared-rules.md` — a **pointer** to the convention. Not a
      copy: grep afterwards to confirm the R1 sentence does not appear here
- [ ] `.claude/agents/cwf-plan-reviewer-improvements.md` — amend the `:9-10` pointer line to
      reach the new pointer; add the cite-`R1`–`R4` line
- [ ] `.claude/agents/cwf-improvements-reviewer-changeset.md` — the same two at `:10-11`
- [ ] `cwf-manage validate` clean

### Step 10: Task 260's own requirements phase (D6)
- [ ] **Do not point the copier at the task directory.** `task-workflow.d/create:19-20` is a
      one-line `exec` into `template-copier-v2.1`, whose `copy_templates` has **no
      single-file mode** and writes unconditionally — `:479` records `-f $dest_file` for
      reporting only and `:505` warns *after* the fact — so a `--destination` of
      `implementation-guide/260-.../` would rewrite the Finished `a-`, `c-` and `d-` files
      from templates
- [ ] Instead: `task-workflow create --task-type=bugfix --task-num=260 --description=…
      --destination=<scratch>/b-copy/` into the scratch leaf, then copy **only**
      `b-requirements-plan.md` into the task directory. This exercises D7's splice end to
      end, through the real copier, rather than hand-authoring a file with `{{…}}` left in
      it. Pass the destination as an **absolute** path
- [ ] Confirm the copy carries `R1`–`R4` **verbatim** by `diff` against the contract
      scratch file — not merely that the file exists
- [ ] Delete only that literal scratch destination path, captured from the invocation —
      never a glob, never a re-derived path
- [ ] Run `/cwf-requirements-plan 260`, out of letter order (`c-` and `d-` are Finished)
- [ ] Expect `workflow-manager status 260` to **drop** — a `Backlog` b-file pulls
      completeness down until the phase is filled. Correct behaviour, not a regression
- [ ] **If the b-phase or its plan review produces a requirement the Finished `c-`/`d-` do
      not satisfy, revise `c-`/`d-` — do not trim the requirement to fit.** A phase that
      cannot change anything is a phase that need not happen; the cost of it changing
      something is accepted here in advance

### Step 11: Verification
- [ ] `prove -r t/` fully green
- [ ] `cwf-manage validate` clean; `stat -c '%a'` on every recorded file matches what its
      step captured, and `actual & ~recorded == 0` holds for each
- [ ] `ls -l .cwf/templates/*/b-requirements-plan.md.template` — all five resolve to the
      same pool file. Record the listing in `g-`
- [ ] `workflow-manager status <n> --workflow` on a newly created bugfix **lists** the
      b-file. This is the criterion that fails if `V21.pm` were not updated alongside the
      symlinks — checking only that the file exists on disk passes under that bug
- [ ] A throwaway `task-workflow create` for each of the five types into a scratch
      destination carries `R1`–`R4` verbatim and in order. No branch, no task-stack push,
      nothing under `implementation-guide/` to delete
- [ ] `/cwf-new-task` with `<type>` omitted still resolves `bugfix` and `discovery`
      distinctly rather than prompting (D2b)
- [ ] Grep the R1 sentence across the tree: it appears in
      `.cwf/docs/conventions/standing-requirements.md` and in task b-files produced by the
      splice, and in **no** template, skill, agent body or `cwf-agent-shared-rules.md`
- [ ] `git diff` shows `cwf-plan-reviewer-misalignment.md`, `alignment-resolve`,
      `.cwf/install-manifest.json` and `INSTALL.md` **unmodified**, and their `sha256`
      values unchanged
- [ ] No `**Template Version**` value changed anywhere
- [ ] `FR4` still means only the security threat categories everywhere it appears
- [ ] `alignment-resolve` emits the new convention with `defects: 0`, **and** the entry
      appears in an **exec-phase** `.out` for a changeset touching only `t/` — a
      well-formed but under-scoped `Applies-to` produces no defect code, so `defects: 0`
      alone would pass green over the fault the omitted glob exists to prevent

## Code Changes
Three behavioural edits and two data edits. `CWF::Common` gains one sub pair — the
resolution point and the extractor — and both consumers call it, so the splice and the
check cannot disagree about what the section is. `template-copier-v2.1` gains a pre-flight
and a range splice. `plan-mechanical-check` gains one comparison on an existing findings
path. `%WORKFLOW_FILES` gains one string in three of its five lists; `SubtaskGate` gains
one carve-out condition. `t/lib/CWFTest/Fixtures.pm` loses its mirroring copy in favour of
delegation, and `t/task-type-inference-rubric.t` gains the assertion tying the hash to the
symlinks. **No new script, helper or module.**

The two shipped text blocks are specified verbatim in
[Interface Design](c-design-plan.md#interface-design); reproducing them here would create a
second source that can drift from the one the design fixes.

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Deviations from c-design-plan.md
Three, each verified against the tree rather than inferred.

- **1. `t/templatecopier.t` is the wrong home for the splice's tests, and `c-`'s account of
  what reads the symlinks is wrong.** `c-` § "Component Overview" assigns the splice tests
  to `t/templatecopier.t`, and `c-:48-49` says the per-type symlinks are "Read by
  `TemplateCopier::Core`". Both point at `.cwf/lib/CWF/TemplateCopier/Core.pm` — which is
  hash-recorded (`script-hashes.json:221`) and which **no production script uses**.
  `template-copier-v2.1` carries its own `discover_templates` (`:233-284`),
  `substitute_variables` (`:415-424`) and `copy_templates` (`:437-513`), and its `use` list
  (`:32-43`) does not include the module. A repo-wide grep finds the module referenced only
  by its own file, by `t/templatecopier.t`, and by task docs — the duplication is already a
  recorded backlog entry (`BACKLOG.md:7731`). So tests written into `t/templatecopier.t`
  would exercise a module the splice does not live in and the copier does not call.
  **Resolution**: the splice goes in the script (as `c-` says elsewhere), and its tests go
  in a new `t/template-copier-standing-requirements.t` following the fork-and-`exec` pattern
  `t/template-copier-baseline-default.t:26-45` already uses for this script. `c-`'s
  conclusion is unaffected — the symlinks still decide what lands on disk — only the
  attribution and the test home change.

- **2. `c-`'s Constraints table is missing `.cwf/docs/glossary.md`.** `c-` declares that
  table "the count", with no number stated in prose, precisely so the set cannot drift —
  and then requires a glossary entry in § "Component Overview" without adding the row.
  `.cwf/docs/glossary.md` is recorded at `script-hashes.json:156`, `0444`, and is **`0400`
  on disk**, so it is a fourth file sitting below its ceiling. The table in this plan has
  thirteen rows, and every value in it was derived from the manifest and `stat` at plan
  time.

- **3. `t/task-type-inference-rubric.t` cannot call `CWF::WorkflowFiles::V21` as it
  stands.** Both `c-` and the previous revision of this file specify the drift assertion
  there and one of them asserted "`.cwf/lib` is already on `@INC`". It is not: the file
  loads only `Test::More`, `FindBin` and `JSON::PP` (`:23-35`). The assertion needs a
  `use lib` and a `use CWF::WorkflowFiles::V21`, which is why Step 4 names them.

Also noted, too small to be a deviation: `c-` cites `cwf-agent-shared-rules.md` at
`script-hashes.json:72` (its `"path"` line) while citing `central-template-pool.md` at
`:101` (its entry-key line). This plan cites entry-key lines throughout. Separately, `c-`
repeats the `$FindBin::Bin` reader target at `:675` and the false "first invocation" claim
at `:801-802` and `:806-807`; both are corrected here, and `c-` should be corrected to
match if it is revised for any other reason — neither changes a decision.

## Findings Rejected At This Review, And Why
Recorded so they are not re-litigated against a weaker version, and so the reasoning is
visible to the exec phase.

- **Replace Step 3's range splice with a `{{standingRequirements}}` token substitution.**
  Genuinely smaller: it removes the second reader call, the range re-verification and the
  fenced-block boundary case, and the token form is the pool template's existing idiom.
  **Rejected on the owner's stated reason, not on the merits of the machinery.** The anchor
  is a *section with a self-documenting comment* precisely so that a maintainer reading the
  template sees what it is for and does not delete it — the owner asked for that shape in
  those terms, and `c-` § "The template anchor (contract)" fixes its wording. A bare token
  moves that protection entirely into the copier's abort message. `c-:760-764` already
  records the same rejection. **This is the one finding worth putting back to the owner**,
  because the cost it buys back is real and the only thing blocking it is a preference the
  owner is entitled to change.
- **Move the drift assertion from `t/task-type-inference-rubric.t` into
  `CWF::Validate::Templates` (`:28-69`), which already loops `supported_types()` and
  `readdir`s the real template directories.** Strictly wider coverage: it would fire at
  every `cwf-manage validate` in every installed tree rather than only under `prove -r t/`
  in this repo. **Not taken in this task**, for two reasons the reviewer itself allowed:
  `c-` requires the assertion to be *observed green before* the symlinks land, which is a
  test-harness property; and it would change user-facing `validate` behaviour for installed
  projects that deliberately removed a shipped symlink, which is a separate decision from
  this task's subject. The reviewer withdrew the finding on the condition that only one home
  is used — so the test-file home stands, and the `Validate::Templates` home is recorded
  here as the natural follow-up rather than lost.
- **Replace Step 10's `mkdir -m 0700 -p` on the literal scratch leaf with
  `CWF::Common::scratch_dir`**, on the ground that `-p` accepts symlinked or foreign-owned
  intermediates while `scratch_dir` (`:133-150`) rejects them. The hazard is real but the
  form is the documented one: `.cwf/docs/conventions/tmp-paths.md` and the `/cwf-new-task`
  skill both prescribe the all-literal `mkdir -m 0700 -p` for an agent-run leaf creation,
  and a second reviewer checked this plan against that convention and found it satisfied.
  Two helpers that *do* call `scratch_dir` run earlier in this same phase, so the base and
  parent are already created under its symlink guard by the time Step 10 runs. **Kept as
  written**; changing the convention is a change to `tmp-paths.md`, not to this plan.

## Known Limits
- **The straddling window is uncovered, by design.** The check is bounded by the
  `## Standing Requirements` heading's presence, so a b-file created before this change and
  authored after it is explicitly **not** a finding — the deliberate trade for not
  misfiring on every in-flight task and every task straddling a CwF upgrade.
- **Whole-section deletion is not caught, and the gap is named.** A reworded section is
  caught exactly; a gutted body is caught. A b-file whose entire `## Standing Requirements`
  section is removed is **not**, because the heading bound cannot separate that from a
  pre-change file — the same ambiguity the bound exists to resolve, running the other way.
  D6's `SubtaskGate` carve-out has the same shape. The remaining control is the changeset
  diff: both deletions are visible as removed lines to the changeset reviewers.
- **A b-file reworded *after* its requirements review is not re-checked.** The check is a
  plan-review resolver, so it runs when a requirements review runs. Closing this means a
  commit-time or `validate`-time check, a larger surface than this task should take.
- **Agent definitions are session-cached.** The three agent/shared-rules edits are not live
  in the session that makes them; their verification is **textual**. Stated so the `g-`
  record is not read as a behavioural test.
- **The per-type step set stays double-encoded**, but no longer undetected: Step 4's
  assertion fails if the symlinks and `%WORKFLOW_FILES` diverge. Detection is not removal;
  the derivation refactor stays a High-priority backlog chore.
- **`V20.pm` is unchanged**, so a v2.0-format task keeps its historical step set. Intended.
- **This is the first invocation of `cwf-markdown-reader` from CwF code on the
  task-creation critical path**, and it adds a new hard-fail mode there. Accepted in `c-`
  as the cost of section-level rather than whole-template override granularity; the
  list-form `--`-terminated invocation, the `__FILE__`-derived exec target and the five
  abort paths are the mitigations.
  **Correction to an earlier revision of this bullet and to `c-`, which both claimed this
  was CwF's *first* invocation of the reader from CwF code.** That is false:
  `CWF::Validate::SectionRefs::_headings` (`.cwf/lib/CWF/Validate/SectionRefs.pm:273-324`)
  invokes it today, under `cwf-manage validate`. Only the task-creation-critical-path
  qualifier is true. The error was not cosmetic — it is why an earlier revision derived the
  invocation from first principles and specified a caller-dependent `$FindBin::Bin` target,
  an exit-code-only status decode and no `--` terminator, all three of which that module
  already solves. Step 2 now follows it.
- **`FR4(a)` (command construction) and `FR4(c)` (integrity / trust boundary) are LIVE.**
  (a) is bounded once, in the shared sub, rather than per callsite — which is what makes it
  checkable. (c) is whole in this task **precisely because there is no override**; when
  `.cwf.local/` lands, the resolved definition may be unrecorded by design and that task
  must restate the boundary rather than inherit this claim.
- **D2's `hotfix` question is still OPEN in `c-` and is not decided here.** This plan
  implements D2 as written: `hotfix` gets the phase like the other four. If the owner picks
  the recorded alternative — the file still lands, so R1–R4 still reach every task, but
  `.cwf/docs/workflow/workflow-steps/requirements.md` states that a `hotfix` b-phase **may**
  default to `Skipped` — it is one paragraph added in Step 9 and changes nothing else in
  this plan.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Decomposition Check
- [x] **Time**: No — under a day
- [x] **People**: No — single author
- [ ] **Complexity**: **Yes** — twenty-six files across six subsystems (a new convention,
      `.cwf/lib`, `.cwf/scripts`, `t/`, workflow docs and agent definitions, plus the hash
      manifest), and a self-application
- [x] **Risk**: No — the three risk-bearing parts each have an owning procedure *and* an
      automated gate: the hashed path (`hash-updates.md` + `validate`), the two encodings
      kept in step (Step 4's assertion), and the splice (Step 3's new test file)
- [x] **Independence**: No — Steps 5–7 exist to turn Step 4 green, Step 8 is useless without
      Step 3, Step 3 is useless without Steps 1 and 2, and Step 10 depends on Step 3

**Verdict**: 1 of 5 signals triggered — no decomposition. The complexity is breadth, not
depth: one decision spine touching many restatements of the same two facts. Splitting it
would separate edits that must land together — symlink and `%WORKFLOW_FILES`,
`%WORKFLOW_FILES` and the `SubtaskGate` carve-out, every file edit and its `sha256` — which
is the failure mode the design was rewritten to prevent.

## Plan Review — implementation (SUPERSEDED — first run, against the a-plan-template design)

Plan revision reviewed: `4af3ffbccdba03a2a27f2765710d04b947c4590d`
Run key: `4af3ffbccdba`

Superseded record, states stripped to prose. All five lenses reported findings against a
revision that placed the block in `a-task-plan.md.template`; that design was rejected by
the owner and the plan rewritten. Reports retained under
`plan-reviews/implementation/4af3ffbccdba/`.

- Security: Step 5's agent-edit spec omitted the precedence clause; the reworded-block
  check could not detect a prose rewrite with intact names; the throwaway-task cleanup
  named no guard.
- Best-practice: report retained; no summary was recorded for this run.
- Improvements: the block-presence instruction was scoped to a file the plan reviewer
  never reviews; five throwaway creations exercised one code path five times; two edits
  duplicated existing statements; Step 2's NFR read had no outcome.
- Robustness: the "block is missing" check named no file and no exemption for pre-change
  tasks; the throwaway-branch removal was order-constrained and could refuse.
- Misalignment: the hash refresh skipped the per-file pre-refresh history check; the
  phase-doc sweep was asymmetric; the four names were duplicated into two agent files
  when a shared hash-recorded file already served both.

## Plan Review — implementation (SUPERSEDED — second run; written against a design two revisions old)

Plan revision reviewed: `47e84cd8c0439f76a81b20b7621f50eec63cc624`
Run key: `47e84cd8c043`

Superseded record, states stripped to prose. All five lenses reported findings against a
revision that kept the four in the b-template, bumped `**Template Version**` as D5's
discriminator, and put the block-deviation check in the misalignment lens. The design has
since moved the definition to a convention doc, withdrawn the version bump entirely, and
moved enforcement into `plan-mechanical-check`. Reports retained under
`plan-reviews/implementation/47e84cd8c043/`.

- Security: Step 7's blanket `chmod 0444` widened hash-pinned files that are `0400` on disk
  (recorded perms are a ceiling, not a target) and `validate` would not catch it; the
  misalignment agent carried the check but its shared-rules pointer line was not among the
  edits, so it would never load the definition it had to diff against; Step 9's
  throwaway-task teardown named no guard on the path it deleted.
- Best-practice: report retained; no summary was recorded for this run.
- Improvements: the symlink/`%WORKFLOW_FILES` drift limit was closable with ~6 lines in
  `t/task-type-inference-rubric.t`, which already computes both halves; `%V21_FILES` should
  be deleted in favour of delegation rather than extended; the `requirements.md` edit was
  additive prose that file's own structure line argued against; the "not changed" claim
  over the rubric test left its `(b,c,h,i)` guard permanently dead.
- Robustness: three tests go red on the symlink step but the plan predicted one, so its
  "green" gates were unreachable; two files labelled "Not hashed" were hash-recorded, one
  of them `0400` on disk so its edit would fail outright.
- Misalignment: two existing tests assert "bugfix has no b-" and were unnamed;
  hash-recorded `cwf-checkpoint-commit` comments the inverted fact and was neither edited
  nor excluded; Step 8 described the copier's substitution instead of invoking it, and the
  natural invocation would overwrite the task's Finished `a-`/`c-`/`d-` files; four
  citations used a retired form; the shared contract scratch file had no path.

The first three of those five are addressed by construction in this revision (the ceiling
rule, the drift assertion, the `%V21_FILES` deletion, the three-red prediction, the
per-file manifest derivation, the scratch path, and the scratch-destination copy for
Step 10). The misalignment-agent finding is moot: that agent is no longer edited.

## Plan Review — implementation

Plan revision reviewed: `08ed1266876aab8bb899e40d76cdcdaede375d7e`
Run key: `08ed12668760`

Reviewers launched: improvements, misalignment, robustness, security, best-practice.
Disk reconcile via `security-review-classify` returned `findings` for all five, matching
the roster with no `missing:` line. Mechanical check (0b): 22 findings, of which two were
genuine and corrected **before** the MAP (an abbreviated `CWF/Common.pm` and
`cwf-new-subtask/SKILL.md:52-53`) — which is why this run key differs from the first hash
taken. The other 20 are the known `path:line`-suffix, brace-expansion and relative
symlink-target false positives.

**`plan-mechanical-check` was deliberately NOT re-run after the MAP.** It owns the
plan-family run boundary and sweeps the previous run's captures; re-running it after the
MAP is what destroyed the design phase's five reports. All five captures for this run were
preserved.

Four of the five lenses converged independently on one cluster — Step 2's new
`CWF::Common` spec — and each finding was verified against the tree or by execution before
being applied. Two claims of my own are withdrawn: that this was CwF's first invocation of
`cwf-markdown-reader` from CwF code, and that `$FindBin::Bin` inside a module is
fixed-path resolution.

### Security Review

**State**: findings

Summary: Shared md_section spec misclassifies signal death and fork failure as success (truncated splice at exit 0), resolves the exec target via the caller's $FindBin::Bin rather than a fixed path, and omits the `--` terminator — all three already solved by the plan's unacknowledged prior art in CWF::Validate::SectionRefs; plus a `mkdir -p` scratch leaf that bypasses scratch_dir's symlink check.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/implementation/08ed12668760/security.md`

### Best-Practice Review

**State**: findings

Summary: Three findings, all in Step 2's CWF::Common spec: the child-exit contract ignores signal death (error-handling.md #174), $FindBin::Bin in a module contradicts the plan's fixed-path claim and breaks the specified t/common.t cases where CWF::SecurityReview's __FILE__ pattern already solves it (modules.md #219/#220), and $errkind is returned last.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/implementation/08ed12668760/best-practice.md`

### Improvements Review

**State**: findings

Summary: Six reductions — token substitution in place of the range splice (Step 3), the drift check in CWF::Validate::Templates rather than a test needing a new use lib (Step 4), drop the copied normalise() echo (Step 8), point at the tested canonical table instead of re-correcting two stale prose copies (Step 9), delete the dead cwf-project.json templates block, and make the requirements SKILL.md edit a pointer.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/implementation/08ed12668760/improvements.md`

### Robustness Review

**State**: findings

Summary: Design's multi-match abort dropped and made undetectable by -n 1; md_section's reader path and failure taxonomy both admit silent-success paths that two existing in-tree callers already solve.

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/implementation/08ed12668760/robustness.md`

### Misalignment Review

**State**: findings

Summary: new library code re-derives a reader-invocation shape an existing validate module already implements, uses a caller-dependent path idiom two in-tree precedents explicitly reject (and which breaks its own unit tests), and claims reuse of a normaliser that lives in a script and cannot be called

Report: `implementation-guide/260-bugfix-seed-all-tasks-with-correct-clear-simple-efficient/plan-reviews/implementation/08ed12668760/misalignment.md`

**Three findings are recorded as rejected rather than applied** — see
§ "Findings Rejected At This Review, And Why". One of them (the token substitution in place
of the section anchor) is rejected only on the owner's stated preference for a
self-documenting anchor, and is worth putting back to the owner rather than settling here.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan 260
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every planned step was executed; see `f-implementation-exec.md` for the step-by-step
record and its five deviations. Four further changes were made that this plan did not
contain, all fixes to code written under it and all found by the `f-` changeset review:
an encoding layer on both of the copier's file handles plus a `check_perl5opt` call; a
real `'readfail'` disposition so an empty template anchor can no longer carry `undef`
line numbers into the splice; `dirname($templates_dir)` in place of an unguarded
`find_git_root()`; and `run_quiet` in place of a process-global STDERR redirect.

The plan's stated Known Limit held as stated: the three agent-definition and
shared-rules edits are verified textually, not behaviourally, because agent definitions
are session-cached and are not live in the session that writes them.

## Lessons Learned

- **The plan's empirical claims about the tree were the ones that broke.** Three of the
  five deviations were assertions about `cwf-markdown-reader` — the line-prefix format,
  which side of `--exact` is trimmed, and what "empty" means for a section that always
  carries its own heading. All three were disproved by running the reader; none needed
  more than three lines to check.
- **"The recorded value" and "what the siblings have on disk" are different facts.** The
  plan conflated them for the new convention. Recorded permissions are a ceiling, so
  `0444` would have been legal — and would have made this the only convention in the
  tree carrying group/other read. Recorded `0444`, written `0400`.
- **Ordering was the whole of the safety argument for the splice.** Running the
  pre-flight before `copy_templates` is what makes every abort leave no task directory
  behind — and the one defect that got past it was reachable precisely because a
  disposition returned `undef` instead of aborting in the pre-flight.
- **A plan cannot budget for the defects a review will find.** Four fixes and two
  regression tests arrived after this plan was complete, which is the argument for
  treating the review MAP as part of implementation rather than as a gate after it.
