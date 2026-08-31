# only copy symlink templates warn on non-symlink - Design
**Task**: 262 (bugfix)

## Task Reference
- **Task ID**: internal-262
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/262-only-copy-symlink-templates-warn-on-non-symlink
- **Template Version**: 2.1
- **Review Anchor**: f60042bfce73a70ca222be994bb28cf454b9271c
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Put the "a template entry is a symlink to its pool file" rule on the path that creates
tasks, using the definition that already exists rather than a new one, and make a refusal
visible.

**Prohibition restated in full** (per
[Restate or Cite](../../.cwf/docs/skills/workflow-preamble.md#restate-or-cite--writing-a-wf-file-that-carries-an-earlier-decision) —
an exclusion cut down to a citation reads as permission): a regular file in
`.cwf/templates/<type>/` is **never** a template source, under any condition. No fallback
reads it, no flag permits it. The owner's words: "it's important that we **only ever** copy
symlink templates, for non symlink files we should generate a warning via stderr".

**The shape of this design is subtraction.** The requirements phase, corrected by five
review lenses, established that the `-l` filter already exists (`template-copier-v2.1:258`),
that the rule this task needs is already written in `CWF::Validate::Templates`, and that the
copier's *second* enumerator is dead code. So the work is: delete one duplicate, share one
predicate, and add one diagnostic. Net line count should fall.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions

### D1 — Extract the per-entry predicate; both readers call it (FR1, NFR3)

- **Decision**: lift the per-entry body of `CWF::Validate::Templates::validate`
  (`.cwf/lib/CWF/Validate/Templates.pm:39-106`) into an exported
  `classify_entry($dir, $type, $name)` returning a classification, and have both
  `validate` and `discover_templates` call it. `validate` keeps its loop over types and its
  violation-record shaping; the copier maps the classification onto refuse-or-accept.
- **Rationale**: the rule this task needs is already written, once, and it is more complete
  than anything the copier would grow on its own — `lstat`/`-l` with a `directory` vs
  `regular file` distinction, then an exact `../pool/<name>` target compare whose own
  comment records that it subsumes wrong-basename, subdirectory-within-pool,
  escape-outside-pool and absolute-target. It already calls
  `CWF::WorkflowFiles::phase_entry_name` for the name check, so it does not restate that
  either. Copying the rule would make a fifth predicate over these directories; calling
  `validate()` wholesale is wrong for the reasons in D1a. Extraction is the only option that
  leaves **one** definition.
- **Trade-offs**: touches a second hash-registered file, widening the change's blast radius
  against FR5's no-regression guard. Mitigated by D1c below, which makes `validate`
  bit-identical **by construction** rather than by assertion; `t/validate-templates.t` is
  then a guard on the construction, not the sole evidence.
  Placement is the real wart: a *creation* path importing from a module named `Validate`
  reads oddly (R2). Accepted rather than fixed — the module's stated subject is exactly "is
  this entry a valid template symlink", and moving the predicate into `CWF::WorkflowFiles`
  would put filesystem-shape checking into the module that owns phase-*name* derivation,
  which is a worse boundary. Recorded so it is not rediscovered as an oversight.

#### D1c — The return shape is `_v`'s existing violation record, not a new one

`_v` (`.cwf/lib/CWF/Validate/Templates.pm:122-127`) already returns
`{ category, file, field, actual, expected, fix }`, and the `field` values are exactly the
statuses this design needs (`entry-name`, `type`, `pool-name`, `target`). A second record
type carrying the same information under different keys would force `validate` to translate
back into the first.

So: **`classify_entry` returns a `_v` record for a violation, and bare `return;` for a clean
entry.** `validate` becomes `my $v = classify_entry(...); push @violations, $v if $v;` —
unchanged output by construction. The copier reads `file` (already
`.cwf/templates/<type>/<escaped name>`, which is FR2's "names the type and the entry" for
free), `actual`, `expected` and `fix`, and so inherits D3's shared repair vocabulary and its
`entry-name` carve-out rather than restating them somewhere that can drift. The copier
ignores `category`; that is the whole cost.

**Bare `return;`, never `return undef`** — `return undef` yields the one-element list
`(undef)`, which is *true* in list context, so a caller writing
`if (my @v = classify_entry(...))` would take the violation branch on a clean entry. Pinned
here because the sub has two callers from the moment it exists.

#### D1d — Check order is load-bearing and the reason travels with the code

`Templates.pm:95-99` records that the raw `$name` interpolated into the `ln -sfn` fix
strings (`:75`, `:102`) is safe **only** because the entry-name check runs first and
`next`s, bounding `$name` to `[a-j]-[a-z-]+\.md\.template` — no quote, `;`, `$`, backtick,
space or newline can reach them. Its own words: *"The safety is POSITIONAL: move that check,
or report an entry-name problem without `next`ing, and this re-opens."*

D1 moves exactly that code. Therefore: **the entry-name test stays the first gate inside
`classify_entry` and returns before any `fix` string is built, and the comment at `:95-99`
moves with the body.** An extraction that carries the logic and leaves the reason behind is
how a documented constraint becomes an accident. `fix` is deliberately **not** escaped — it
is name-bounded instead — which is the one exception to D4's escape-in-the-producer rule and
is annotated as such in [Interface Design](#interface-design).

#### D1a — Rejected: call `CWF::Validate::Templates::validate()` from the copier

It takes a `$git_root`, iterates **every** supported task type, and `die`s on an `opendir`
failure. That turns a per-entry in-loop check into a whole-tree scan with a fatal path — at
odds with FR3 (warn, continue) and FR5 (well-formed trees unchanged), and it would report
violations in types the run has nothing to do with.

#### D1b — Rejected: `path_contained` for the containment half

`CWF::Common::path_contained` (`Common.pm:196-205`) is exported, already imported-adjacent,
and does `abs_path` on both sides — a genuine containment test. It is still the wrong choice
here: the exact-form compare is **stricter** (it also rejects `../pool/other.md.template`,
which would silently write a file under the wrong phase name), **simpler** (a string
compare), and performs **no filesystem resolution**, so it has no TOCTOU window at all
rather than a narrowed one. Recorded because `path_contained` is the obvious reach and the
next reader deserves the reason it was passed over.

### D2 — Delete the dead second enumerator (FR4)

- **Decision**: delete `get_phase_sequence` (`:292-313`) and `compute_next_action`
  (`:316-364`), and drop the two now-unused `$templates_dir, $task_type` parameters from
  `copy_templates` (`:562`) that exist only to feed the latter.
- **Rationale**: `get_phase_sequence` has exactly one caller, `compute_next_action` (`:324`),
  which has **no caller anywhere** — verified by grep over `.cwf/` and `t/`. The live
  `nextAction` is `name_to_action($templates->[0])` at `:609`, from the already-filtered
  `discover_templates` queue. FR4 ("one enumeration, one predicate") is therefore satisfied
  by **subtraction**: with the dead pair gone, no code path in the file decides what counts
  as a phase template except the one D1 shares. Adding an `-l` test to `get_phase_sequence`
  would satisfy FR4's letter, keep a sub with no caller, and add the fifth predicate NFR3
  forbids.
- **Trade-offs**: ~70 lines deleted, one `opendir` removed, one regex removed. The risk is
  the ordinary dead-code risk — a reflective caller a grep cannot see. Discharged against
  `.cwf/docs/dead-code-audit.md`'s six categories in
  [Dead-Code Verdict](#dead-code-verdict) below rather than asserted, because category 4 is
  precisely what I got wrong earlier in this task.

### D3 — One diagnostic per refusal, on stderr, prefixed `[CWF] WARNING:` (FR2, NFR2, OD-5)

- **Decision**: add a `warn_msg` sibling to the existing `die_msg` (`:50-53`) —
  `print STDERR "[CWF] WARNING: @_\n"` with no exit — and emit exactly one line per refused
  entry, carrying the type, the escaped entry name, what was found, what was expected, and
  the repair.
- **Rationale**: this resolves [OD-5](a-task-plan.md#open-decisions) toward the suite-wide
  `[CWF]` convention rather than the file's bare `Warning:` at `:645`. The tie-breaker is
  BACKLOG.md:830, which records a decision to migrate this script's remaining
  `print STDERR "Error: …"` blocks onto the `[CWF]`-prefixed helper: a new bare `Warning:`
  line would add one more site to that migration. `warn_msg` beside `die_msg` also means the
  eventual lift of both into `CWF::Common` moves a pair, not a singleton.
- **Repair vocabulary is `Validate::Templates`'**, not a second wording: "Re-run
  'cwf-manage update' to restore symlinks, or 'ln -sfn ../pool/$name …'" (`:75`). An
  operator must get the same instruction from creation as from `cwf-manage validate`.
  **Except** where that module withholds it: it deliberately emits **no** `ln -sfn` fix for
  the `entry-name` category, because `_v` interpolates the name into an unquoted shell
  command and that category's trigger is a planted name (`:58-62`). The copier inherits that
  carve-out exactly — a refusal caused by a malformed *name* names no command.
- **The existing `:645` overwrite warning is left alone.** Restyling it is the backlog
  item's work, not this task's, and touching it would put unrelated bytes inside FR5's
  byte-identical guard.

### D4 — Escaping happens in the producer; `_escape` stays private (NFR3, NFR4)

- **Decision**: `classify_entry` returns **already-escaped** display fields, exactly as
  `validate` builds them today. `_escape` is **not** renamed and **not** exported.
- **Rationale**: the escape exists for exactly this case, with its reasoning recorded at
  `Templates.pm:111-115`. A third copy of a five-line security-relevant regex is the
  outcome NFR3 forbids — but the record already arrives escaped (D1c), so the copier never
  needs to call the escaper. Exporting it would create public surface with **no caller**,
  which is the dead-surface shape D2 deletes thirty lines earlier, and would touch every
  existing call site in a hash-registered module for a cosmetic rename.
  Escaping in the producer is also the stronger form: an export can be forgotten, a
  pre-escaped field cannot. FR4(c)'s sink is a line-oriented stderr stream read by the
  **agent** running `/cwf-new-task`, and an entry named `evil\na-task-plan.md.template`
  would otherwise forge a second line.
- **Trade-off**: `escape_untrusted` would be a better name than `_escape`, and renaming is
  cheap. Declined anyway — renaming is not this task's work, and it spends FR5's
  blast-radius budget on cosmetics. If a later caller genuinely needs raw-string escaping,
  promote it then, with a caller in hand.
- **The one field that is deliberately not escaped is `fix`** — see
  [D1d](#d1d--check-order-is-load-bearing-and-the-reason-travels-with-the-code).

### D1e — The copier keeps its own candidacy filter and its own two fatal checks

**This is the correction every one of the five design-review lenses reached independently,
and it is the difference between D1 being a refactor and D1 being a loosening.**

`validate` and the copier do not have the same failure posture, and the extracted body
carries `validate`'s. Three things must therefore stay on the copier's side of the call:

1. **The candidacy filter stays where it is.** `discover_templates:255` already does
   `next unless $file =~ /\.template$/`. Keep it, and call `classify_entry` only on entries
   that pass. This is a *candidacy* test, not a *validity* rule — the validity rule stays
   single-homed, which is what FR4 and NFR3 actually ask for.
   An earlier draft of this design instead gave the classifier a third
   `undef`-vs-`entry-name` state to express "does not present as a phase template", and had
   `validate` map it back. That was authoring a new predicate in order to avoid authoring a
   new predicate — the fifth rule D1 exists to prevent — and it is dropped. With the filter
   left in place: `README` is skipped silently as today (FR5's spirit), a **directory**
   named `a-task-plan.md.template` still reaches the classifier (AC1), and
   `a-task_plan.md.template` still classifies `entry-name` (OD-1's partial delivery).
   `validate` needs no compensating branch, because nothing was taken from it.

2. **The broken-symlink `exit 2` stays, and it is the copier's.** `validate` **never stats
   the target**: its only `-e` (`Templates.pm:94`) sits inside the *wrong*-target branch and
   merely picks a label. When `$link eq "../pool/$name"` it returns clean — so a symlink of
   the exactly-correct form whose pool file is **missing or is a directory** is `ok` to
   `validate`. `t/validate-templates.t:71-82` (TC-V4) pins this: the dangling case there is
   a violation only because the link *string* differs.
   Left as the earlier draft had it, `classify_entry` would return clean, `@templates` would
   be non-empty so D5's floor would not fire, and the failure would surface as an `open`
   error at `:598` — **exit 3, mid-loop, after `copy_templates` created the destination
   directory**. That is precisely the half-created task directory
   `standing_requirements_preflight`'s comment (`:441-449`) exists to prevent, and it would
   be a regression introduced by subtraction on the template *trust* path. FR5 does not
   catch it, because a dangling link is not a well-formed tree.
   **Therefore**: after a clean classification, `discover_templates` performs its existing
   `-f $pool_file` test and takes its existing `exit 2` (`:269-275`), unchanged. This is not
   a second validity predicate — it is a *readability-of-the-source* check the validator has
   never made and does not want.

3. **The `readlink` failure stays `exit 2`, not a module `die`.** `Templates.pm:78-79` does
   `readlink($path) // die "[CWF] Validate::Templates: readlink $path failed: $!\n"`. Reached
   from `/cwf-new-task` that is **exit 255** with a *validation* module's prefix, replacing
   the copier's `Error: Cannot read symlink … exit 2` (`:262-266`) — and it is the same
   objection [D1a](#d1a--rejected-call-cwfvalidatetemplatesvalidate-from-the-copier) raises
   against calling `validate()`, surviving the rejection.
   **Therefore**: the copier calls `classify_entry` inside an `eval` and converts a thrown
   error into its own `exit 2` with its own message. One `eval`, explicit, and
   `CWF::Validate::Templates` is left exactly as it is — the alternative (a new status the
   classifier returns and `validate` maps back to a `die`) adds the translation branch D1c
   removes.

Net: `classify_entry` owns *validity*. The copier owns *candidacy*, *readability* and *exit
posture*. AC9's two frozen `exit 2` paths survive with their codes intact.

### D5 — Warn and continue, with a floor (FR3, FR6, FR7)

- **Decision**: `discover_templates` refuses and warns per entry, then `main` applies a
  floor before any write: if **no** entry was accepted, `die_msg` and create nothing.
- **Rationale**: FR3's warn-and-continue is the owner's literal "warning", and it is a trade
  about *one* missing phase — not a licence to exit 0 over an empty task directory, which is
  the "report a task as created when it is incomplete" failure the second user story exists
  to prevent.
- **The `a-` case is decided: a refused `a-` entry does *not* trip the floor.** It warns
  like any other. Reason: the floor exists to catch a wholly broken type directory, and
  singling out one letter would re-introduce a per-letter rule of exactly the kind D1 and D2
  are removing. `a-` is not special to the copier — `nextAction` reads the queue head
  whatever letter it is.
- **FR6 gets a second, distinct line**, not a special case in the first: when the refused
  entry is `b-requirements-plan.md.template`, emit an additional `[CWF] WARNING:` naming the
  consequence that `standing_requirements_preflight` (`:454-463`) will no-op and this task
  receives no standing requirements. That preflight returns `undef` by design when the
  b-template is absent from the selected set, so the refusal silently disarms a second gate;
  a distinct line is the cheapest thing that makes it not silent.
- **Floor placement is load-bearing**: it must fire before `copy_templates` creates the
  destination directory, for the same reason `standing_requirements_preflight` runs at
  `:718` — "failing before any write is what makes 'creates no task' true rather than
  aspirational" (`:441-449`).
- **The floor exits 2, not 1.** `die_msg` (`:50-53`) is `exit 1`, which this script reserves
  for invalid *arguments*; every "the template tree is wrong" exit in the file is `2`
  (`:243`, `:264`, `:271`). A wholly unusable type directory is that class, and
  `.cwf/scripts/command-helpers/task-workflow.d/create:20` `exec`s the copier so the code
  reaches the caller unfiltered. So the floor prints `[CWF] ERROR:` and exits 2 directly
  rather than routing through `die_msg`. Recorded because reaching for `die_msg` is the
  obvious move and it would silently reclassify the failure.

### D7 — Document the new diagnostics where the script already documents them (NFR3)

`b-requirements-plan.md` NFR3 requires the new diagnostic to be documented where the
copier's other diagnostics are, or an explicit statement that no catalogue exists. **A
catalogue does exist**: the header comment's `# Exit codes:` block (`:26-30`). So the
question is answered rather than dropped:

- `:29`'s exit-2 description gains the refused-entry floor alongside the existing "template
  directory missing, pool file missing".
- A short `# Warnings:` line is added beneath it naming the `[CWF] WARNING:` refusal, so the
  message is a documented interface rather than an incidental string.
- `CWF::Validate::Templates`' own header `Usage:` block (`:15-18`) advertises `validate`
  only and gains `classify_entry`.

Three lines of comment across two files. Called out as a decision because a documentation
clause with no design home is a clause that does not happen.

### D8 — `template_phase_entries` still asserts the refused file: accepted, named, not fixed

Carried forward from `b-requirements-plan.md` FR3 residual 2, which an earlier draft of this
design dropped. **Restated rather than cited, because it is a consequence the next phase
must not rediscover as a surprise**:

`CWF::WorkflowFiles::template_phase_entries` (`.cwf/lib/CWF/WorkflowFiles.pm:133-169`)
derives the phase set from entry **names** and applies **no** symlink test. So after a
refusal, status, `CWF::TaskState` and the subtask gate all still expect the phase file the
copier deliberately declined to write. FR6 handles one instance of this class — the `b-`
entry disarming `standing_requirements_preflight` — with its own second warning line. The
general case is **not** fixed here: extending the rule into the shared enumerator is
[OD-1](a-task-plan.md#open-decisions), which the owner has not reopened.

This means § Data Flow's "every entry now reaches the same predicate" is true **within the
copier** and not across the library. Stated plainly so the sentence is not read as more than
it claims.

### D6 — `template-copier-v2.0` is not touched (OD-2)

- **Decision**: leave it. Do not fix, do not delete.
- **Rationale**: it carries the identical `-l` skip and has no reachable caller —
  `.cwf/scripts/command-helpers/task-workflow.d/create:20` execs v2.1 directly, not through
  `CWF::VersionRouter`. Its
  disposition is already held by BACKLOG.md:8993 and BACKLOG.md:7709; deleting it here would
  resolve a recorded item as a side effect of an unrelated task, and fixing it would spend
  the change budget on a path nothing reaches. **Stated so the asymmetry is deliberate**: after
  this task the two copiers disagree, and that is recorded rather than accidental.

## System Design

### Component Overview

- **`CWF::Validate::Templates`** — *owns the validity rule*. Gains one export,
  `classify_entry` (the per-entry body, extracted, returning the existing `_v` record).
  `validate` becomes a loop that calls it and collects what it returns. `_escape` stays
  private. External behaviour unchanged **by construction** (D1c).
- **`CWF::WorkflowFiles`** — unchanged. Still owns `phase_entry_name`, which
  `classify_entry` calls for the name check; the pattern is not restated anywhere. Note
  `template_phase_entries` remains symlink-blind — see
  [D8](#d8--template_phase_entries-still-asserts-the-refused-file-accepted-named-not-fixed).
- **`template-copier-v2.1`** — *becomes a caller for validity, and keeps its own posture*.
  `discover_templates` keeps its `/\.template$/` candidacy filter, its `-f $pool_file`
  check and its `exit 2` codes (D1e), and delegates the *validity* judgement to
  `classify_entry`. Gains `warn_msg` and the floor. Loses `get_phase_sequence`,
  `compute_next_action`, and two `copy_templates` parameters.
- **`cwf-manage validate`** — unchanged, and that is the point: the same rule now fires at
  creation *and* at validation, so the two cannot drift.

### Data Flow

```
main
 └─ discover_templates(dir, type)
     └─ for each readdir entry:
         next unless /\.template$/                          ← candidacy, stays here (D1e-1)
         eval { classify_entry(dir, type, name) }            ← validity, shared
           │  └─ on throw ──► exit 2, copier's message       (D1e-3)
           ├─ violation record ──► warn_msg(one line from file/actual/expected/fix, D3)
           │                        └─ if name eq 'b-requirements-plan.md.template'
           │                               warn_msg(standing-requirements consequence, FR6)
           └─ clean (bare return) ──► -f $pool_file or exit 2  (D1e-2, frozen path)
                                       └─ push to @templates
 └─ FLOOR: @templates empty ──► [CWF] ERROR, exit 2, nothing written   (D5)
 └─ standing_requirements_preflight(@templates, dir)         (unchanged, :718)
 └─ copy_templates(@templates, …)                            (2 fewer params, D2)
      └─ nextAction = name_to_action($templates->[0])        (unchanged, :609)
```

The arrow that matters: **every entry that presents as a template reaches the same validity
predicate**, and the copier's accept set is a subset of what `validate` calls clean. Scoped
deliberately — it is true within the copier, and *not* across the library, because
`template_phase_entries` still applies no symlink test ([D8](#d8--template_phase_entries-still-asserts-the-refused-file-accepted-named-not-fixed)).

## Interface Design

### `CWF::Validate::Templates::classify_entry($dir, $type, $name)`

Returns **a `_v` violation record** for a bad entry, and **bare `return;`** for a good one.
The record is the one that already exists (`Templates.pm:122-127`), unchanged:

```
{
  category => 'TEMPLATES',                # constant; the copier ignores it
  file     => '.cwf/templates/<type>/<escaped name>',
  field    => 'entry-name' | 'type' | 'pool-name' | 'target',
  actual   => <escaped display string>,   # 'regular file', 'directory', or the escaped target
  expected => <display string>,           # e.g. "symlink to ../pool/<name>"
  fix      => <remediation string, or undef for 'entry-name'>,
}
```

- **No new record type, and no `status` enum.** `field` already carries the classification.
  `validate` is then `my $v = classify_entry(...); push @violations, $v if $v;` — its output
  unchanged by construction, not by assertion (D1c).
- **`file` gives FR2 "names the type and the entry" directly**, already escaped.
- **`fix` is deliberately unescaped**, and is the only field that is. It interpolates the
  **raw** entry name into a copy-pasteable `ln -sfn` command, and is safe solely because the
  entry-name gate runs first and returns, bounding the name to `[a-j]-[a-z-]+\.md\.template`
  (D1d). It is `undef` for `field => 'entry-name'` — that category's trigger *is* a planted
  name, so it gets no command. A refusal caused by a malformed name names no command.
- **No `pool_file` field.** An earlier draft returned one, justified as keeping the
  path-resolution count from growing. That rationale was wrong: once the link is known to be
  exactly `../pool/<name>`, the caller forms the path with no syscall either way. The field
  bought one less path construction and cost a key present in only one return state, so it
  is dropped.
- **Not a candidate at all** — `.`, `..`, `README` — never reaches this sub from the copier,
  because the `/\.template$/` filter at `:255` stays in `discover_templates` (D1e-1).
  `validate` continues to pass every entry and continues to get an `entry-name` violation
  for a stray `README`, exactly as today.

### `warn_msg(@msg)` in `template-copier-v2.1`

`print STDERR "[CWF] WARNING: @_\n"`, no exit. Sibling of `die_msg` (`:50-53`), same shape
minus the `exit 1`. One call per refused entry, plus FR6's second line where applicable.

## Constraints

- **Perl, core modules only**; POSIX-portable, macOS system perl; `use utf8;` in every
  touched file.
- **Two hash-registered files change** (`template-copier-v2.1`,
  `CWF::Validate/Templates.pm`). `.cwf/security/script-hashes.json` must be updated through
  the sanctioned path, and each script restored to its **recorded** mode — a ceiling, so a
  bumped `0700` on a `0500`-recorded script now fails validate. `.pm` modules carry no
  `permissions` key and stay `0600`.
- **FR5 is the binding compatibility guard**: on a well-formed tree, stdout (markdown and
  JSON), exit status, created file set and permissions are byte-identical. Every decision
  above is inert on a tree with no violations — the classifier returns `ok` for every entry,
  no warning is emitted, the floor does not fire.
- **`validate`'s behaviour must not change** — the extraction is a refactor, and
  `t/validate-templates.t` is the guard.
- This is the live `/cwf-new-task` path for this repository; a regression blocks the task
  that would repair it.

## Dead-Code Verdict

Required before D2 deletes anything, per `.cwf/docs/dead-code-audit.md`. Category 4 is
listed first because getting it wrong is what produced the false FR4 premise this task
already corrected once.

| Category | `get_phase_sequence` | `compute_next_action` |
|---|---|---|
| 4. Reflective / runtime | none — the file has no `exec`, no dispatch table, no symbolic call. `CWF::VersionRouter` constructs *script* names (`template-copier-v2.1`), never sub names, and `.cwf/scripts/command-helpers/task-workflow.d/create:20` execs this script directly | none, same |
| 1. Static direct (same file) | `compute_next_action:324` — **alive only via a dead caller** | none |
| 2. Static cross-module | none — grep over `.cwf/` and `t/` returns definition sites only | none |
| 3. Same-file private | covered by 1 | none |
| 5. Tests-only | none — no `t/` file names either | none |
| 6. Advertised surface | not in POD, not exported (this is a script, not a module), not named in `script-hashes.json` beyond the file itself | none |
| **Verdict** | **DEAD** (transitively) | **DEAD** |

`copy_templates`' `$templates_dir` and `$task_type` parameters are unreferenced in the sub
body (`:562-703`); they are vestigial arguments from when it fed `compute_next_action`.
Dropping them is part of the same deletion, and `main:719` is the only call site.

**Confidence and its limit**: verified by grep across `.cwf/` and `t/` this session, plus
reading `main` (`:706-722`) and `copy_templates`' `nextAction` computation (`:609`). What
this does not cover is a consumer project's own code calling into this script's internals —
it cannot, since it is a script and not a module, which is why category 6 is a clean "none".

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: >1 week? — No. One extraction, one deletion, one diagnostic, plus tests.
- [ ] **Complexity**: 3+ distinct concerns? — **No, and the design reduced it.** The
      requirements phase called this "borderline, and it moved" because FR6/FR7 added a
      second concern and the containment widening threatened a third. D1 collapses them:
      containment is not separate work, it arrives with the shared predicate. What remains
      is one concern (share the rule) plus two small consequences of it (D3, D5).
- [ ] **People**: >2 people? — No.
- [ ] **Risk**: high-risk components needing isolation? — No. Two hash-registered files, but
      FR5 and `t/validate-templates.t` bound both.
- [ ] **Independence**: separable parts? — D6 is explicitly declined, and the deferred
      OD-1/OD-3 remain separate items rather than in-scope parts.

**Verdict**: 0 signals. The requirements phase's "1 approaching" has receded — the
containment widening no longer adds a concern, because D1 gets it for free. No
decomposition.

## Validation
- [ ] `validate`'s behaviour unchanged after the extraction (`t/validate-templates.t` green,
      TC-V1..V12a)
- [ ] Well-formed-tree run byte-identical to the unchanged script — stdout, exit status,
      created file set, permissions (FR5/AC5)
- [ ] **Dangling exact-form symlink**: `../pool/<name>` present, pool file absent → `exit 2`,
      **nothing created** (D1e-2). This is the case four review lenses independently caught;
      it must be a test, not a claim.
- [ ] **Unreadable symlink** → `exit 2` with the copier's message, not a module `die`/255
      (D1e-3, AC9)
- [ ] **Floor**: every entry a non-symlink → `exit 2`, no destination directory (AC7, D5)
- [ ] **One line per refused entry** — count asserted, not just presence (AC8)
- [ ] **Crafted name**: newline + control character → exactly one stderr line, escaped (AC8);
      shell metacharacter in the name → `fix` is `undef` and no `ln -sfn` text is emitted
      (D1d)
- [ ] **`README` stays silent** on a tree that is otherwise clean (FR5's spirit, D1e-1)
- [ ] **`b-` refusal** emits the standing-requirements consequence line (AC6, FR6)
- [ ] Each new test demonstrated red against the pre-change script before the fix (AC11)
- [ ] Tests built on `t/template-copier-standing-requirements.t:57-68`'s `make_repo`, against
      a synthetic tree — never the repository's own `.cwf/templates/` (AC10)
- [ ] `.cwf/security/script-hashes.json` updated; `cwf-manage validate` clean; both scripts
      at their **recorded** modes
- [ ] Header diagnostics updated in both files (D7)
- [ ] `.cwf/docs/abstractions/central-template-pool.md` § "Where it leaks" **narrowed, not
      deleted**. Its first bullet asserts *four* disagreeing readers. This task closes the
      worked example (`a-task_plan.md.template` copied then dropped) because `classify_entry`
      calls `phase_entry_name` — but **two readers survive**: `template-copier-v2.0`
      (deliberately, [D6](#d6--template-copier-v20-is-not-touched-od-2)) and
      `template_phase_entries` ([D8](#d8--template_phase_entries-still-asserts-the-refused-file-accepted-named-not-fixed)).
      Rewriting the bullet to say the invariant is now enforced would be a **worse** record
      than the stale one, because it would stop anyone looking. Record what closed and what
      did not.

## Open Decisions Carried Into Implementation

- **OD-1 (owner, still open)**: the backlog entry's Fix step 2 — filtering the copier's
  candidates through `phase_entry_name` with an `exit 2` posture — is **not** in this scope,
  recorded as a deviation in `b-requirements-plan.md`. Note that D1 *partially* delivers it
  as a side effect: `classify_entry` calls `phase_entry_name`, so the copier does gain the
  name check. What it does not gain is the `exit 2` posture — D5 warns instead. If the owner
  wants the entry's stated behaviour, that is a change to D5, not to D1.
- **FR1's containment half — ACCEPTED by the owner.** Recorded here as settled: D1 delivers
  it, because the shared predicate includes the exact-target compare. Declining would have
  meant *adding* a bypass so the copier could accept a target the shared rule rejects, which
  is strictly more work than accepting.

  **What was accepted is narrower than an earlier draft of this design claimed, and the
  difference is recorded so the acceptance is not read as broader than it is.** The
  exact-form compare constrains the entry in `.cwf/templates/<type>/`. It says **nothing**
  about `.cwf/templates/pool/<name>` itself, which `validate` never inspects: a pool entry
  that is itself a symlink to an arbitrary path passes every check here, because `-f` and
  `open` (`:598`) both follow symlinks, and its content is then variable-substituted into
  the created task. Nothing regresses — this is the pre-existing posture, unchanged by this
  task — but it is *not* closed, and the abstraction-doc edit above is scoped accordingly.
  Whether to validate pool entries is a separate question, not opened here.

## Plan Review — design

Plan revision reviewed: `59557e269adf45cc87c5c937e523728bc910f1e6`
Run key: `59557e269adf`

**All five lenses returned findings, and four of the five independently reached the same
one** — that reusing `validate`'s predicate drops the copier's broken-symlink `exit 2`. That
convergence is why [D1e](#d1e--the-copier-keeps-its-own-candidacy-filter-and-its-own-two-fatal-checks)
exists; the design as first written would have introduced a regression by subtraction.

### Security Review

**State**: findings

Summary: D1 extracts a predicate that has no dangling-target check, so the copier's fatal-before-write broken-symlink gate at :270 disappears and a dangling exact-form link now yields a half-created task directory (D5's floor does not catch it); the plan also records FR1's containment half as delivered when pool entries themselves remain unvalidated and followed on read; and the extraction moves the raw-$name `fix` string whose safety Templates.pm:96-99 states is positional, without requiring that ordering or annotating `fix` as the deliberate unescaped exception to D4.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/design/59557e269adf/security.md`

### Robustness Review

**State**: findings

Summary: The extraction inherits validate's failure semantics, which are not the copier's — 'ok' does not imply the pool file exists (TC-V4 proves validate is a string compare), so the frozen -f/exit-2 broken-symlink path is silently dropped and can now fail mid-write; classify_entry also carries a fatal readlink die onto the creation path, the same defect D1a rejects validate() for. The undef-vs-entry-name discriminator is undefined, the positional safety of the unescaped ln -sfn fix string is not carried into the move, and the Validation list omits the floor, count and crafted-name ACs.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/design/59557e269adf/robustness.md`

### Improvements Review

**State**: findings

Summary: the shared template-entry check is being given a new record type, a new exported escaper with no caller, and a third "is this even a candidate" state that the calling script's existing filename filter already covers — reusing the existing violation record and leaving that filter in place makes the extraction a pure refactor

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/design/59557e269adf/improvements.md`

### Misalignment Review

**State**: findings

Summary: Reusing validate's predicate loses the copier's broken-symlink and unreadable-symlink exit-2 paths that AC9 preserves, since an exact-form dangling link is 'ok' to validate and no -f check survives; the requirements' recorded FR3 residual 2 (template_phase_entries still asserts the refused phase file, with no symlink test) is dropped from the design entirely; the central-template-pool "Where it leaks" update is specified as a falsification when two of the four disagreeing readers survive (v2.0 by D6, template_phase_entries by omission); and D1's extraction does not carry Templates.pm's recorded positional-safety invariant that keeps the ln -sfn fix strings out of reach of a planted entry name.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/design/59557e269adf/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: Three findings against the Perl and Go best-practice sets. (1) classify_entry's status enum has no value for the copier's two frozen exit-2 conditions, and the shared rule does not detect a broken exact-form symlink at all, so the extraction converts a fatal path to a warning against NFR4/AC9 (Go error-handling-design checklist; PBP 176/179). (2) NFR3's requirement to document the new diagnostic — added in direct response to the requirements-lens review — is dropped from the design without a reason, and the module header's Usage block is not updated for the two new exports (PBP 178/190, documentation 86). (3) The interface spec says the classifier returns undef where PBP 124 requires bare `return;` to be list-context correct.

Report: `implementation-guide/262-bugfix-only-copy-symlink-templates-warn-on-non-symlink/plan-reviews/design/59557e269adf/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
D1 (reuse `CWF::Validate::Templates` as the copier's validity rule, exporting
`classify_entry`) was implemented as designed and is what made the change net-negative in
production lines: the copier's two private phase-shape predicates were deleted, and the
`[a-j]` pattern left the file entirely. D1e-1 held — the `\.template$` **candidacy** filter
stayed local, because deciding what to look at is not the same question as deciding what is
valid.

One documented departure, mandated by the implementation plan: the design's `fix => undef`
for the `entry-name` category was **not** implemented, because it would have voided
`t/validate-templates.t:240`'s injection guard.

## Lessons Learned
The design's real contribution was reframing the question. The task arrived as "add a check to
the copier"; the design asked instead which component already knows what a valid template
entry is, and the answer removed code rather than adding it. A check placed where the
knowledge already lives is a deletion; the same check placed where the bug was observed is an
addition.

Where the design was thin: it specified the refusal but not the **floor** (what happens when
refusals leave nothing to copy). The floor was added at exec, and its first version asserted a
cause it had not established — one message claiming "every entry was refused" for three
distinct conditions, two of which warn nothing. A design that names a new failure path should
also name the state that path can leave the caller in.
