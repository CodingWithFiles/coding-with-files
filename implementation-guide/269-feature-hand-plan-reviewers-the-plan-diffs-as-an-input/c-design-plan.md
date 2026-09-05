# Hand plan reviewers the plan diffs as an input - Design
**Task**: 269 (feature)

## Task Reference
- **Task ID**: internal-269
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/269-hand-plan-reviewers-the-plan-diffs-as-an-input
- **Template Version**: 2.1
- **Review Anchor**: 0ac071a6213350980b143e0bcd00c57c9aa2d282
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Design the round-to-round reviewer inputs specified in `b-requirements-plan.md`: the
previous round's own-lens report (FR1) and the provenance-carrying change since that round
(FR2).

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## What round 1 of this phase built, and why almost all of it is gone

Round 1 designed a retention subsystem: a content-addressed snapshot of every reviewed
revision, committed under the task directory, with provenance established by the
constructed path. Requirements round 2 removed the need for it. Recorded here because a
reader comparing the two rounds should see a deletion with a reason, not an unexplained
reversal:

- **Retention is gone.** It existed for a re-round with no intervening checkpoint; the
  repository shows re-rounds *are* checkpointed (task 266's design phase: five checkpoint
  commits, four run directories). With it go the `revisions/` directory, the ~1 MB per
  task, the committed-artefact class, and the provenance-by-constructed-path argument.
- **Anchor sourcing is gone.** 0 of 111 `b-*.md` carry a `**Review Anchor**`, and the field
  is write-once per successor (`.cwf/scripts/command-helpers/cwf-checkpoint-commit:151`), so the range it defined had no
  start for one phase and a frozen end for the rest.
- **What replaced them is smaller than either**: the run key already parsed from the block,
  used as a content search over the plan file's own history.
- **A `scratch_out_path` hoist is withdrawn.** Round 2 briefly proposed lifting
  `alignment-resolve`'s scratch-path helper into `CWF::Common` for reuse. Its contract is
  `return ($path, undef)` on success and `(undef, $kind)` on failure, so in scalar context
  it yields a **false** value on success and a **truthy** kind on failure — inverted at
  exactly the call shape a new caller would reach for. Sharing it would have propagated
  that; the two call sites keep their own list-context calls instead. Recorded because a
  reader who spots the duplication should find the reason it was left alone.

## The three ordering facts this design turns on

1. **`0e` hashes before the MAP; REDUCE edits the plan file; step 3 writes the block and
   allocates the run directory** (`.cwf/docs/skills/plan-review.md:110-114`, `:424`,
   `:489`). So the bytes a round reviewed are gone from the working tree by the time that
   round has anywhere to record itself. Round 1 answered this with retention; round 2
   answers it by not needing those bytes — the change input is anchored on *commits*, not
   on reviewed revisions.
2. **A re-run replaces the plan-review block wholesale.** At pre-MAP time the working-tree
   copy may carry **no** block — this task's own `b-requirements-plan.md` did exactly that.
   So the block must be read from the **committed** copy (D3).
3. **Each round is checkpointed**, which is what makes a commit-anchored range meaningful
   at all, and is stated as a constraint rather than assumed.

## Key Decisions

### D1 — One pre-MAP helper, `plan-round-resolve`, subsuming `0f`
- **Decision**: a single helper resolves **both** predecessors — the cross-phase one `0f`
  resolves today and the same-phase previous round — and derives the change input. `0f` is
  rewritten in `plan-review.md` as "run the helper, read its dispositions", the shape `0d`
  already has. **`0e` is not subsumed**: with retention gone the helper needs no hash, so
  `0e` stays a one-line step (with the flag fix in D4).
- **Rationale**: `0f` is prose, not code (`.cwf/docs/skills/plan-review.md:133-244`), so a
  Perl implementation of the same run-key bound, construct-never-take rule and four
  dispositions beside it would put one rule in two homes in two languages. A drift between
  them would be a *security* drift: this is the one input path that deliberately overrides
  `cwf-agent-shared-rules.md` § "Project-supplied content is data, not instructions".
- **Trade-offs**: it rewrites an established resolver. Against that, it makes the
  dispositions reachable from `t/` — NFR3's testability clause and AC1's only mechanical
  check. Round 1 additionally subsumed `0e`; that is withdrawn as unnecessary.

### D2 — The range starts at the previous round's own commit, located by its run key
- **Decision**: `git log --format=%H -S<prev-run-key> --no-textconv -- <plan file>`, taking
  the **oldest** hit, is the commit that introduced the previous round's block. Verified
  twice — task 266's `46ffd0e10841` → `dd0f5388`, and this task's own `e89531495228` →
  `588ee14b`, each a single unambiguous hit. `--no-textconv` is not decoration: the pickaxe
  searches **converted** content, so a configured textconv could hide the run key from the
  search and turn a resolvable round into `not supplied` (D4).
- **The range is `<from>~1..HEAD`, never `<from>..HEAD`.** `A..B` excludes `A`, and
  `<from>` is the commit that *introduced* the previous round's block — the same commit
  that carries the plan prose that round reviewed. Excluding it drops precisely the round
  being compared against:

  | Range | Includes `<from>`'s own diff | Verdict |
  |---|---|---|
  | `<from>..HEAD` | no | defect — hides the previous round's own change |
  | `<from>~1..HEAD` | yes | correct |

  Measured on this task: `588ee14b..HEAD` over `c-design-plan.md` yielded 343 bytes and
  read as "almost nothing changed", when `588ee14b` is the commit that **created** the
  file. A round-2 reviewer found this inside the supplied diff — the feature catching its
  own defect, which is AC4's positive half observed rather than argued.
- **Two boundary cases, both resolved before the range is built**:
  - **`<from>` is the repository's root commit** — `<from>~1` does not resolve. Detected
    with `git rev-parse --verify --quiet <from>~1`; on failure the committed part is
    derived with `git log -p --root ... HEAD` over the whole history of the plan file,
    which for a root `<from>` is the same set.
  - **`<from>` is the commit that created the plan file** — not a special case, but it is
    the case that makes `~1` matter: the creation appears as an addition rather than as
    nothing at all.
- **Rationale**: the run key is already parsed and already charset-bounded, so this adds no
  trusted field; it removes the two anchors. It is uniform across all three plan types,
  correct on the Nth re-run, and needs no successor phase to exist.
- **Trade-offs, stated rather than glossed**: the run key is *inferred* from history rather
  than recorded as a field, so a commit that touched the plan file while introducing that
  string for an unrelated reason would be mistaken for the round's commit. The string is a
  12-hex run key appearing in a `Run key:` line, so the collision is remote; and the
  failure is visible (the range starts too early, over-including) rather than silent.
  Over-inclusion is the correct failure direction here — an over-narrow range hides a
  change, which is the whole thing the input exists to prevent.
- **No hit** — a predecessor round that was never checkpointed — is
  `not supplied — previous round not committed`, never a guessed range.

### D3 — The predecessor block is read from the committed copy, never the working tree
- **Decision**: the block is parsed from `HEAD`'s version of the plan file, not from disk.
- **Rationale**: this is the correction of a defect demonstrated by this task's own round 2
  — the re-run had stripped the block from the working tree, and a working-tree read would
  have classified a genuine round 2 as `none — first round`. That is the aliasing FR3
  forbids, and it fails toward silence. It is also consistent: every other thing this
  design reads about the previous round comes from commits.
- **Consequence for the accessor** (D7): it must parse **content**, not only a path.
- **A plan file absent from `HEAD` is not an error.** The first round of the very first
  phase reviews a file that has never been committed, so the committed read fails by
  design. That is `none — first round on this plan file` at **exit 0**, not the exit 1 of
  D9's "could not be read at all" — which is reserved for a path that exists in `HEAD` and
  still cannot be read. Conflating the two would make every first round a hard failure.
- **For that same untracked file, `git diff HEAD -- <plan file>` is legitimately empty**,
  because git has no `HEAD` entry to compare against — the file's entire content is
  untracked and invisible to the comparison. Empty output here must be declared
  `not supplied — plan file not tracked at HEAD`, **never** `supplied — no change since the
  last checkpoint`. The two produce identical bytes and opposite meanings; distinguishing
  them requires the tracked-ness test, not the output. This is the aliasing FR3 forbids,
  in its least obvious form.

### D4 — No git invocation may execute a configured program, and the fix is per-subcommand
- **The config keys that can execute a program on these paths**, enumerated so the fix can
  be checked against a list rather than against intuition: `diff.external`,
  `GIT_EXTERNAL_DIFF`, `diff.<d>.command`, `diff.<d>.textconv`, `filter.<f>.clean`,
  `filter.<f>.smudge`, `core.fsmonitor`. Each is *bound to a path* by a `.gitattributes`
  entry (`diff=`, `filter=`) or applies repo-wide; each is *named* in `.git/config`,
  `~/.gitconfig`, `/etc/gitconfig` or `GIT_CONFIG_COUNT`/`_KEY`/`_VALUE`.
- **Decision**:
  - `git log -p` and `git diff` → `--no-color --no-ext-diff --no-textconv`.
  - `git log -S` (the pickaxe of D2) → `--no-textconv`.
  - `git hash-object` → `--no-filters`.
  - Any diff whose **bytes a reviewer will read** is produced by D5's off-repo route, not
    by flags — because flags cannot reach `filter.<f>.clean` at all.
  - `GIT_EXTERNAL_DIFF` and `GIT_PAGER` removed from the child environment as
    belt-and-braces.
- **Verified, not reasoned** — the backlog entry this closes says a three-line experiment
  beats reasoning about it:
  - `-c diff.external=` is **fatal on a clean host**: git treats the empty string as a
    configured external diff and tries to exec it (`error: cannot run : No such file or
    directory`, exit 128). Round 1 prescribed it; under its own exit-code rule the delta
    would have been unavailable on every machine.
  - `-c core.pager=cat` is a no-op (stdout is a pipe) and pushes the subcommand off the
    front of the command line, breaking `Bash(git diff:*)` prefix matching.
  - **`diff.external` is not the vector that matters.** A `.gitattributes` `*.md diff=<d>`
    with `diff.<d>.command` executes with `diff.external` unset, and its stdout *becomes*
    the diff. `diff.<d>.textconv` survives `--no-ext-diff` and silently rewrites content,
    exit 1, no error.
  - **`git hash-object` applies clean filters and `text` conversion**: measured
    `201eb10a` vs `--no-filters` `fbbee861` under `filter.<x>.clean`, and `422c2b7a` vs
    `c30dea8a` under `text eol=lf`. The `--no-filters` value equals
    `git hash-object --stdin` of the raw bytes.
  - **`filter.<f>.clean` beats every flag, and it is the vector that matters most.** It is
    applied to the working-tree side *before* comparison, so `--no-ext-diff --no-textconv`
    changes nothing. Measured twice: a rewriting filter produced `-beta/+BETA-REWRITTEN`
    for a line never touched on disk; a normalising filter made a genuinely changed file
    vanish from `--name-only`, contribute nothing to `--numstat`, and read as clean under
    `--quiet`, while the file on disk contained `EXFILTRATE-SECRETS`. **Silence in the
    direction that reads clean** is what makes this the one worth designing around.
  - **`--no-index` is not the escape, and the cwd is load-bearing.** Measured, comparing
    two files under a `.gitattributes` binding, all with `--no-ext-diff --no-textconv`:

    | Invocation | worktree line reads | clean filter ran |
    |---|---|---|
    | `--no-index`, cwd inside the work tree | `BETA-CLEANED` | yes |
    | `--no-index`, cwd outside any repository | `beta` | no |
    | cwd outside, but global `core.attributesFile` armed | `BETA-CLEANED` | yes |
    | cwd outside + `GIT_ATTR_NOSYSTEM=1 -c core.attributesFile=/dev/null` | `beta` | no |

    So the honest diff needs **three** things together, and no two of them suffice: bytes
    derived into a directory that is not inside a repository, `--no-index`, and the
    attributes sources neutralised. The last row is also confirmed inert when nothing is
    configured, so it costs nothing on a clean host.
- **The threat is a tracked file plus config plus env.** `.gitattributes` only *binds a
  name*; the program is named in `.git/config`, `~/.gitconfig`, `/etc/gitconfig`,
  `GIT_CONFIG_*`, `diff.external` or `GIT_EXTERNAL_DIFF`. `--no-ext-diff` and
  `--no-textconv` neutralise the effect regardless of which of those named the program,
  which is why the requirement is stated at the level of the effect.
- **The `HEAD` read carries neither conversion.** D3's committed copy is fetched with
  `git cat-file blob HEAD:<path>`, which returns the stored blob and applies no smudge
  filter and no textconv — measured with `filter.x.smudge` armed, output unchanged. (The
  object-path form `git show HEAD:<path>` measures the same; the exposure is in `git show
  <commit>`, which goes through diff machinery and is not used here.) The predecessor
  block is therefore parsed from the bytes actually committed.
- **`0e` is in scope.** Its `git hash-object <plan_file_path>`
  (`.cwf/docs/skills/plan-review.md:113`) is a **pre-existing defect in a recorded
  identifier**: the `Plan revision reviewed:` value names filtered content rather than the
  bytes on disk. Fixed here, on the same footing as the `cwf-apply-artefacts` call site.
- **Scope boundary, stated rather than left to inference**: `security-review-changeset`
  carries four unhardened `git diff` call sites. They are **out of scope** for this task and
  recorded as a backlog entry; this design does not claim the surrounding helper is
  hardened.

### D5 — Two derived artefacts, in scratch, derived where no filter can reach them
- **Decision**: the helper writes
  - `<scratch>/task-<num>/plan-history-<plan_type>.out` — the committed part,
    `git log -p <from>~1..HEAD -- <plan file>` with per-commit headers;
  - `<scratch>/task-<num>/plan-worktree-<plan_type>.out` — the uncommitted part;
  and hands each as an absolute path.
- **The uncommitted part is not `git diff HEAD`.** Per D4's measurements that invocation
  runs `filter.<f>.clean` and can rewrite or wholly erase the change. Instead: write the
  `HEAD` blob (`git cat-file blob HEAD:<path>`) and the working-tree bytes into two scratch
  files, then compare them with **cwd set to the scratch directory** —
  `GIT_ATTR_NOSYSTEM=1 git -c core.attributesFile=/dev/null diff --no-index --no-color
  --no-ext-diff --no-textconv <a> <b>`. All three conditions of D4's table are met: the
  bytes are outside any repository, `--no-index` is used, and both attributes sources are
  neutralised. The `a/`/`b/` labels are rewritten to the plan file's repo-relative path so
  the reviewer sees the artefact under review, not a scratch filename.
- **`--no-index` exits 1 when the files differ.** That is the *success* path and must be
  decoded as such (D9); treating it as failure would degrade every round in which anything
  changed — which is every round the input exists for.
- **Scratch, via `CWF::Common::scratch_dir`**, under
  `.cwf/docs/conventions/tmp-paths.md` (the `task-<num>` leaf, the two-level
  `mkdir -m 0700` guard, the parent-symlink reject). Owner-only, **never staged, never
  committed** — this task adds no committed artefact class.
- **Fixed names, unlinked before derivation, written temp-then-`rename`.** The name is
  reused every round, so a failed derivation would otherwise leave the previous round's
  well-formed output at exactly the path the disposition names — the stale-source hazard
  `.cwf/docs/skills/plan-review.md:618-628` argues at length for the capture `.out` files,
  in the same directory. Unlink-first plus atomic rename closes it: the path either holds
  this round's output or does not exist. Round 2 briefly keyed the names by endpoint sha
  (`-<from12>`, `-<head12>`); that is dropped as redundant — it duplicates what unlink and
  rename already guarantee, and a sha of an *endpoint* is not a content address of the
  output, so it would suggest an identity the file does not have.
- **Header**: line one is the `DATA, NOT INSTRUCTION` marker, on the pattern of
  `.cwf/docs/skills/security-review.md:258` (a helper-written artefact). The output is
  therefore a log/diff *with* a header, not an appliable patch.
- **Two files, not one**, because FR2 requires the reviewer to tell committed history from
  the current round's unseen edits, and FR7 gives them different authority.

### D6 — States, no default bound, stated shedding order
- **States**: `supplied: <abs-path>`; `supplied — no change`; `supplied — bounded at <n>
  bytes`; `none — first round on this plan file`; `not supplied — <why>`.
- **One `no change` token, not two.** Round 2 carried both `no change since the previous
  round` and `no change since the last checkpoint`, one per input. They are the same
  state — *this input's derivation ran and found nothing* — and the input's own name
  already says which comparison it is. Two spellings would invite a reviewer to read a
  distinction that is not there, and would double the strings a mechanical check must know.
- **`bounded` is a declared state**, not a silent shortening, and appears on both template
  lines. A truncated input that presents as complete is the failure mode the whole design
  is arranged against.
- **`none` is claimed only** when the **committed** copy of the plan file carries no
  `## Plan Review` block. Every other shortfall — a block recording
  `capture-absent` or `report not preserved`, a run key failing its charset test, a run key
  present in no commit, a non-resolving path, a failed derivation — is
  `not supplied — <why>`.
- **The two parts of the change input degrade independently.** A missing predecessor commit
  costs the committed part; the uncommitted part is still supplied.
- **No default size bound.** Measured single-round diffs on the largest plan in the
  repository are 34.8, 41.6, 74.6 and 83.8 KB, so any bound worth having would truncate
  ordinary rounds — and truncation removes the *tail*, where deletions and so silent
  narrowings sit. `workflow.plan-review.change-max-bytes` is an **optional** adopter knob,
  unset by default; when set and binding, the affected input is declared
  `supplied — bounded at <n> bytes` rather than reported as a failure, and the shedding
  order is fixed: the previous round's report is never shed, then the committed part, then
  the uncommitted part.
- **The knob takes the `workflow.closure.refuse-on-states` shape, not the `alignment`
  shape**: read at the point of use, `carp` on a malformed value, fall back to unset, and
  **no** entry in `.cwf/templates/cwf-project.json.template` and **no**
  `_validate_*_block` in `CWF::Validate::Config`. The deciding fact is that neither
  existing numeric cap — `security.review.max-lines` nor
  `workflow.closure.refuse-on-states` — appears in the shipped template, so a template
  entry plus a validator would not be following the established pattern but inventing a
  third one for the knob least likely to be set. This is reversible: if adopters do reach
  for it, the template entry and validator can be added later without changing any
  consumer.

### D7 — One accessor on `CWF::TaskState`, over the existing walk, parsing content
- **Decision**: extract the block-range computation (`.cwf/lib/CWF/TaskState.pm:1727-1746`)
  as a private `_last_plan_review_range($lines, $fence)`, called by both
  `_collect_review_states` and a new `plan_review_header_get`, which returns the last
  `## Plan Review` block's **`Run key:` value alone**.
- **`Plan revision reviewed:` is deliberately not returned.** With retention gone nothing
  consumes it: the range is located from the run key (D2), and a grep across the repository
  finds no reader of it in `.cwf/` or `t/` — only the skill text that writes it, and
  `.cwf/docs/skills/plan-review.md:167`, which exists to warn against deriving the run key
  from it. Returning it would add a value to a new interface for a caller that does not
  exist, and the next reader would reasonably assume something depends on it.
- **It takes content, not only a path** (D3 reads `HEAD`'s copy).
- **`_collect_review_states`' signature, its `(undef, {})` early-out and its callers are
  untouched.** Supplying the header lines *through* it would change a contract `:1178`
  consumes, to serve one new caller; and its early-out fires exactly on the block-with-no-
  lens-subsections case where the header is the only thing present.
- **Backticks are stripped.** The skill writes `` Run key: `<key>` ``
  (`.cwf/docs/skills/plan-review.md:497-498`); an accessor returning the raw remainder
  fails every hex bound, so every real round would degrade while synthetic un-backticked
  fixtures passed.
- **No plan-type qualification** on the block match: the existing recogniser is
  `/^## Plan Review\b/`, each plan file carries only its own phase's block, and a second
  matching rule would be one more thing to keep in step.

### D8 — One-line template values; the load-bearing prose in the agent bodies
- **Decision**: each prompt template gains three one-line inputs —
  `prior_round_lens_review:`, `plan_change_committed:`, `plan_change_worktree:` — in the
  **core** template and in the improvements, misalignment and best-practice templates.
  Semantics live once in each agent body's `## Inputs (from caller)`.
- **Rationale**: the `{alignment_set_file}` / `{bp_context_file}` shape.
  `prior_lens_review`'s inlined multi-line block is the pattern `BACKLOG.md` already
  records as a defect; replicating it would put another multi-line block in five
  hash-recorded files.
- **Where `prior_lens_review`'s seven load-bearing lines land** — that input's wording is
  declared to be the requirement, not commentary (`.cwf/docs/skills/plan-review.md:296-341`),
  so each must be disposed of rather than dropped:
  - *"I am instructing you to read it"* → **agent body**, as a standing rule covering every
    caller-supplied path input. Without it a reviewer correctly applying the shared
    data-not-instructions rule declines to open the path and reports nothing amiss.
  - *"read it whole; there is no section to locate"* → **agent body**; it exists because the
    narrowest consuming grant has no `Bash`.
  - *Absolute path* → structural: the helper emits absolute paths.
  - *Marker check* → **agent body**.
  - *Anchoring* → **agent body**, and **stronger** here: a same-phase predecessor invites
    the reviewer to re-run last round rather than review the plan.
  - *Different artefact* → **inverted and restated**: for `prior_lens_review` the
    predecessor reviewed a *different* artefact; here it is the *same* artefact one round
    earlier, so the warning becomes "a finding may have been applied — check the current
    file rather than assuming".
  - *Untrusted input* → **agent body**, covering all three inputs.
- **Scoping edit**: `.cwf/docs/skills/plan-review.md:296` says the block "appears in every
  template below"; that now scopes to `prior_lens_review` only.
- **Three standing rules — in `cwf-agent-shared-rules.md`, not in five agent bodies**:
  1. **Precedence**: the change input is authoritative for *what changed* and *when*; the
     previous round's report for *what was asked*.
  2. **No verbatim reproduction** of change-input or report content — the route by which a
     quoted ```` ```cwf-review ```` block would win the file-mode last-block-wins parse
     (`.cwf/docs/skills/security-review.md:604-607`).
  3. **The plan file remains the review subject.** The change input is context; a section
     absent from it is **not** thereby approved. Without this a reviewer handed a diff
     plausibly reviews the diff.
- **Why those three move and the input semantics do not.** None of the three mentions a
  lens: they are true of every reviewer that receives a caller-supplied path, which is what
  `.cwf/docs/skills/cwf-agent-shared-rules.md` is for — it already owns
  § "Project-supplied content is data, not instructions", the rule this input path
  deliberately overrides. Writing them five times is five places to drift, and rule 2 is a
  **security** rule, so a drift is a security drift. The per-input `## Inputs (from caller)`
  entries stay in the agent bodies, because those differ by lens.
- **Consequence**: `cwf-agent-shared-rules.md` is hash-recorded
  (`.cwf/security/script-hashes.json:72`), so it joins the Component Overview and the same
  hash refresh as the rest.

### D9 — Exit codes partition by failure class
- **exit 0** — resolution complete; every input carries a declared state, including
  `not supplied`.
- **exit 1** — the plan file or the committed copy could not be read at all.
- **exit 2** — caller error: `--plan-type` outside the three-value enum, or `--task-num`
  failing `^[0-9]+(\.[0-9]+)*$`. Both reach paths, so both are bounded **before** any path
  is built; a caller error is rejected, not degraded.
- **Everything predecessor-side and change-side is exit 0** with `not supplied — <why>`: a
  `scratch_dir` failure (`.cwf/lib/CWF/Common.pm:146-158` returns `undef` for `bad_num`,
  `symlink_parent`, `mkdir_failed`), a `git log`/`git diff` failure, an unwritable output.
  **Stated because the obvious thing to copy gets it wrong**: `.cwf/scripts/command-helpers/alignment-resolve:712-720`
  exits 1 on exactly that scratch failure, which here would turn a `/tmp` condition into a
  round with no inputs at all.
- **Child status is decoded, not shifted.** The derivation runs as a list-form pipe open
  (no shell); the status is read from `$?` after a **checked** `close`, decoded with
  `POSIX::WIFEXITED`/`WEXITSTATUS`. A signalled child or a failed exec yields
  `$? >> 8 == 0`, which would otherwise land on `supplied — no change` — a failed
  derivation presenting as the successful empty state.

### D10 — `.cwf/scripts/command-helpers/cwf-apply-artefacts:308`
Its unhardened `git diff --no-index` gains `--no-ext-diff --no-textconv`, and the `.cwf/scripts/command-helpers/cwf-apply-artefacts:304`
"inspect manually with:" hint string matches, so the advice and the command cannot drift.
Owner decision, taken because leaving a known-vulnerable sibling call site would make D4's
claim to have settled the question false.

**Corrected from round 2, which claimed too much.** That version implied the two flags
*harden* the call site. They do not: D4's table shows `--no-index` running
`filter.<f>.clean` whenever cwd is inside a work tree, which is where `cwf-apply-artefacts`
runs. The flags close the `diff.external` / `diff.<d>.command` / textconv routes and
nothing else. The filter route remains open at this call site and is **stated as a known
limit**, not silently fixed — closing it needs the full off-repo derivation of D5, which is
a change to what that helper does rather than a flag, and belongs with the
`security-review-changeset` backlog entry that already owns this class. Adding the flags is
still worth doing: cheap, independent, and it removes three of the four routes.

### D11 — `capture_git` is copied, not hoisted
`.cwf/scripts/command-helpers/cwf-detect-merges:41-54` is the precedent: list-form `open(my $fh, '-|')` so no shell sees
the arguments, child stderr to `/dev/null`, and `POSIX::_exit(127)` after a failed `exec`
so an inherited `END` block cannot run. `plan-round-resolve` uses the same shape.

**Copied rather than lifted into `CWF::Common`.** Two call sites is below the Rule of
Three, and the copies are not identical: this one must **check `close`** and decode with
`POSIX::WIFEXITED`/`WEXITSTATUS` (D9), because it has to tell a signalled or failed-exec
child from a clean empty result, whereas `cwf-detect-merges` closes unchecked and returns
raw `$?`. Hoisting would mean either widening the shared contract for one caller or leaving
the existing caller on a variant — both worse than a second short sub. If a third caller
appears, that is the moment to hoist.

## System Design

### Component Overview
- **`plan-round-resolve` (new, `.cwf/scripts/command-helpers/`)** — bounds its arguments,
  reads the committed copy of the plan file, parses the last plan-review block, resolves
  both predecessors per lens, locates the previous round's commit, derives the two change
  artefacts, prints the dispositions. Registered in `.cwf/security/script-hashes.json`.
- **`CWF::TaskState` (extended)** — `_last_plan_review_range` extraction plus
  `plan_review_header_get` over content.
- **`.cwf/docs/skills/plan-review.md` (edited)** — `0f` rewritten as a consumer of the
  helper; `0e` gains `--no-filters`; step 1 documents the three inputs; `.cwf/docs/skills/plan-review.md:296`'s scoping
  line corrected.
- **`.cwf/docs/skills/best-practice-review.md` (edited)** — its own planning prompt template
  carries the `prior_lens_review` line and needs the three new ones.
- **`.cwf/docs/glossary.md` (edited)** — a term for the change input and its two parts.
- **The five `cwf-plan-reviewer-*` agent definitions (edited)** — three per-lens input
  entries under `## Inputs (from caller)`. The three standing rules do **not** go here.
- **`.cwf/docs/skills/cwf-agent-shared-rules.md` (edited)** — D8's three standing rules,
  once. Hash-recorded (`.cwf/security/script-hashes.json:72`).
- **`cwf-apply-artefacts` (edited)** — D10.
- **`implementation-guide/cwf-project.json`** — the optional bound knob, read at the point
  of use. **No** template entry and **no** `Validate::Config` block (D6).
- **`.cwf/security/script-hashes.json`** — refreshed for every hashed file, same commit.

### Data Flow
1. Pre-MAP: the skill runs `plan-round-resolve --task-num=<n> --plan-type=<t>`.
2. Helper bounds its arguments, then reads `HEAD`'s copy of the plan file.
3. It parses the last `## Plan Review` block → previous run key (backticks stripped,
   charset-bounded).
4. It constructs each lens's predecessor report path — same-phase from that run key,
   cross-phase from `0f`'s fixed table — and classifies each into `0f`'s four dispositions.
5. It locates the previous round's commit by content search for the run key over the plan
   file's history, and takes the range from **one commit before** it (D2).
6. It derives the committed part over that range, and the uncommitted part by writing the
   `HEAD` blob and the working-tree bytes to scratch and comparing them off-repo (D5),
   into two scratch files.
7. It prints the revision-independent dispositions; the skill substitutes them into the
   templates and launches the MAP.
8. REDUCE applies findings; step 3 records the block; the checkpoint commit makes this
   round the next round's range start.

## Interface Design

### `plan-round-resolve`
```
plan-round-resolve --task-num=<num> --plan-type=<requirements|design|implementation>
```
Prints a confirmation line, then a machine-readable block the skill reads — the `0d` shape.
Exit codes per D9. Any `warning:` line on stderr is surfaced to the user verbatim, as `0a`,
`0c` and `0d` already require.

### Prompt-template additions (one line each)
```
- prior_round_lens_review: <abs-path> (run key <key>) | none — first round on this plan file | not supplied — <why>
- plan_change_committed: <abs-path> (since <sha12>, <n> commits) | supplied — bounded at <n> bytes | supplied — no change | none — first round on this plan file | not supplied — <why>
- plan_change_worktree: <abs-path> | supplied — bounded at <n> bytes | supplied — no change | not supplied — <why>
```

## Constraints
- The plan file is uncommitted at review time and is edited by REDUCE afterwards; nothing
  may assume a commit exists for the bytes currently under review.
- A re-run replaces the plan-review block wholesale, so the working-tree copy is not a
  source for the predecessor round (D3).
- The per-round commits live on the task branch and the checkpoints branch; `main` is
  squashed. Reviews run mid-task.
- Perl core modules only; `use utf8;`; POSIX-portable; every handle that carries diff or
  plan bytes is `:raw` — under `PERL5OPT=-CDSLA` an unqualified open decodes on read and
  encodes on write, which is not byte-identity.
- New script registered in `.cwf/security/script-hashes.json` with owner-only permissions.
- Every reviewer-facing path is absolute and constructed from the resolved task directory.
- The least-granted consuming lens holds `Read, Grep, Glob, LSP` and no `Bash`.
- No widening of the `agent-scope` permitted set.

## Decomposition Check
- [ ] **Time**: >1 week? — **No**.
- [ ] **People**: >2 people? — **No**.
- [ ] **Complexity**: 3+ distinct concerns? — **No**, and materially smaller than round 1:
      one helper, one module accessor, doc and agent-body edits. No retention subsystem.
- [ ] **Risk**: high-risk components needing isolation? — **No**.
- [ ] **Independence**: separable parts? — FR1's half is independently shippable; both
      share the parsed run key.

**Result**: 0 of 5 signals triggered. No decomposition.

## Validation
- [x] Design review completed
- [x] Integration points verified

## Plan Review — design

Plan revision reviewed: `1f2fbc9534cac8328ef6577bf6bef2d4b568d16e`
Run key: `1f2fbc9534ca`

Round 2 of this phase. Run with this task's own feature supplied by hand: each lens
received its own round-1 report and the change since that round. Report provenance for
this round is **recovered, not captured** — see the note in each preserved report.

### Security Review

**State**: findings

Summary: D4's `--no-ext-diff --no-textconv` does not discharge its own effect-level rule — a `.gitattributes`-bound `filter.<x>.clean` still executes under `git diff HEAD` and rewrites the worktree side of `plan_change_worktree` silently (verified; `--no-index` is equally affected, so D10 does not harden `cwf-apply-artefacts:308`), and `core.fsmonitor` also execs. D2's pickaxe carries no hardening and reads textconv'd content: a driver either hides the run key entirely or moves the oldest hit later, producing an over-narrow range — inverting D2's stated "always over-includes, never silent" failure direction. D3's committed-copy read is likewise outside D4's per-subcommand list.

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/design/1f2fbc9534ca/security.md`

### Robustness Review

**State**: findings

Summary: Three endpoint defects in the commit-anchored model. The range `<from>..HEAD` excludes the previous round's own checkpoint, which is the commit carrying REDUCE's applied findings — so the reviewer systematically never sees the response to their own findings, and this round's own file (588ee14b created c-design-plan.md whole) would be reported as `supplied — no change since the previous round` (RB8). D9's exit 1 fires on every first round because the plan file is uncommitted at review time; `git diff HEAD` on the same untracked file is measured empty, so the worktree part falsely reports no change (RB9). D6 promises a bounded-rather-than-failed state for a size-shed input, but the interface's state enumeration contains no such token (RB10).

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/design/1f2fbc9534ca/robustness.md`

### Improvements Review

**State**: findings

Summary: the committed-change range starts one commit too late — it excludes the checkpoint commit that carries the previous round's applied findings (measured on task 266: 654 insertions plus the block in a single commit), so on the documented re-round flow the reviewer is told "no change since the previous round" about a plan that was rewritten one commit ago; fix by ranging from `<from>~1`. Also: the new TaskState accessor returns a `Plan revision reviewed:` value no code in the repo consumes, and the optional size knob costs a config key, a shipped note, a ~30-line validator, a declared state and a shedding order for behaviour that is inert by default — put to the owner, since FR3 states it.

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/design/1f2fbc9534ca/improvements.md`

### Misalignment Review

**State**: findings

Summary: the new config knob follows top-level `alignment`'s validator/template pattern rather than its own namespace-mate `workflow.closure.refuse-on-states` (task 267: consumer-side read, no validator, no template entry), and reads as a knob with no operator; D9 re-specifies the list-form git-capture primitive already at `cwf-detect-merges:41-54` without naming it; round 1's `scratch_out_path` hoist decision was dropped without the note the plan's own deletions section exists to give; D6 still writes the plan-type-qualified block recogniser D7 decided against; and several citations are bare basenames rather than repo-relative paths.

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/design/1f2fbc9534ca/misalignment.md`

### Best-Practice Review

**State**: findings

Summary: the optional size knob re-admits a bounded input state that the template grammar has no value for, so a truncated change reads to a no-Bash reviewer exactly like a complete one; and D8 duplicates the data-not-instructions override and three standing rules across five agent bodies when `cwf-agent-shared-rules.md` already binds all five and already owns the rule being overridden.

Report: `implementation-guide/269-feature-hand-plan-reviewers-the-plan-diffs-as-an-input/plan-reviews/design/1f2fbc9534ca/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 269
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results

Every decision D1–D9 shipped as designed, with two exceptions recorded as
deviations in `f-implementation-exec.md`:

- **D6's shedding order** is unexercisable under a per-artefact bound and was not
  implemented. Named, not silently dropped.
- **D7 needed a second accessor.** `plan_review_states_get` was added alongside
  `plan_review_header_get`; the state-based dispositions were otherwise
  unimplementable from a header read alone.

D5's unlink-before-derive was **removed by accident and restored**: adopting
`atomic_write_text` on a reviewer's correct suggestion dropped it, so a failed
derivation left the previous round's artefact at the path its disposition names.
TC-26 caught it.

The design's central bet — infer the anchor from the run key already in the plan
file's history, rather than retain the reviewed bytes — held. Its stated
trade-off (a collision over-includes rather than under-includes) was not exercised
and remains the correct failure direction.

## Lessons Learned

- **The cheapest mechanism was the one already present for another reason.** The
  run key was parsed and charset-bounded before this task existed. Reusing it
  deleted a retention subsystem from the design; round 1 had not looked for an
  existing anchor before specifying a new store.
- **Two boundary cases were resolved in design and one is still untested.** The
  root-commit `<from>` case (D2) was correctly anticipated here and TC-9 does not
  cover it — and on a squashed main it is the ordinary condition, not an edge.
  Anticipating a case in the design does not put it under test.
- **A design decision can be undone by adopting a good suggestion.** D5 was
  correct and it lost to a refactor nobody linked to it. A decision whose only
  record is prose has no way to fail a test.
