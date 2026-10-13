# Re-review reviewer-driven fixes in exec phases - Design
**Task**: 302 (feature)

## Task Reference
- **Tracker ID**: internal-302
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/302-re-review-reviewer-driven-fixes-in-exec-phases
- **Template Version**: 2.1
- **Review Anchor**: 60f688fe848ec5a38a944aba0132b968568d5499
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Define architecture and design decisions for Re-review reviewer-driven fixes in exec phases.

**Base design.** Task 276's
`implementation-guide/276-discovery-what-belongs-in-the-review-cap-denominator/c-design-plan.md`
is the base: The Invariant, D1–D4, D6, D7, D9, Interface Design and Adversarial Cases are
adopted as written **except where a decision below says it departs**. D5 (subtask end adoption)
and D8 (`--attest`, the `manual` kind) are **not built** (owner decision, `a-`). This file
records only what 276 did not settle, what the codebase has changed since, and the design of
the in-phase gate (`b-` FR8/FR9), which 276 did not cover.

**What changed in the codebase since 276** (measured this phase):

- Task 295 replaced the `git add -N` sweep into the real index with a **private index** — a
  copy of the live index under the task scratch dir, selected by `GIT_INDEX_FILE` inside the
  helper process (`security-review-changeset` ~403–438). 276 D3's "what dies" list (`END`
  restore, forked-child guard, signal handlers, `@UNTRACKED_TO_RESET`) is **already gone**.
  D3's remaining content is the tree-to-tree diff.
- **No round record exists.** 276 D1 places the automatic `reviewed` end on "the round record,
  written by `cwf-checkpoint-commit`". There is no such record, and a checkpoint-time write
  cannot serve this task: a fix round runs **before** the checkpoint and must start where the
  previous round of the same phase ended. See D-B.

**Owner decisions taken at design review (2026-10-08)**, restated because each changes `b-`:

- **No cutover.** A task whose exec round predates recorded ends is not exempted; its closure
  refuses `round-end-unusable` and one more round clears it. Rationale: an upgrade is itself a
  task, its `f-` Step 8 runs the new helpers, and a top-level task requires an empty stack, so
  no other task is in flight. `b-` FR8's "Rounds that predate recorded ends" bullet is amended.
- **PARTIAL rounds are gated too.** The gate's reference is the phase's latest round in which
  at least one lens ran, not only a fully terminal one. `b-` FR8 is amended.

**Owner decisions taken after planning (2026-10-08, Pass 2)**: the same gate for `d-` (`b-`
FR14, D-I); in `d-` and `g-`, every finding fully resolved before closure and no third round
without the owner's choice (`b-` FR15, D-J); `g-` fix rounds must be terminal (D-E).

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Terminology

- **terminal review round** — the glossary's existing term (`.cwf/docs/glossary.md`, `mark`):
  a round with `$members > 0`, every launched lens in `%REVIEW_TERMINAL`, no bars. Only such a
  round's end moves the mark. Reason tokens use this term (`no-terminal-round`).
- **latest round** — plain words, not a new term, with **one** meaning in every phase: the
  phase's round record with the greatest run-key epoch among those `phase_round_records`
  returns as verifying (D-B/D-I). Whether that round is *usable as the gate's reference* is a
  separate test: COMPLETE or PARTIAL (`f-`, `d-`); every launched lens terminal (`g-`, owner
  decision — checked in the D-J clause, not in `latest_end`). It never moves the mark.

## Key Decisions

### D-A — The producer emits the end on every run (adopts 276 D1/D2/D3)

- `security-review-changeset` builds the end tree in its existing private index: stage tracked
  modifications and deletions plus the already-filtered untracked list, then set every excluded
  path back to its start-tree entry (or remove it if absent from the start), then `write-tree`.
  This is 276 D2's "start tree overlaid with non-excluded changes only", built in the index
  Task 295 already provides — no second index.
- The changeset becomes `git diff --no-renames --no-ext-diff --no-textconv -z <start-tree>
  <end-tree>` (276 D3). **Every** diff whose text reaches a reviewer carries `--no-ext-diff
  --no-textconv`, so config-file `diff.external` and `diff.<driver>.textconv` cannot make the
  reviewer read something other than the tree.
- **The window record is emitted on every run**, not only on breach:
  `# window-record window <40hex start> phase <x> production <n> cap <n> files <n> end <40hex>`.
  `# breach` keeps its shape **unchanged** — no `end` (owner decision at 302.1's `d-`: the
  breach grammar stays exact and `end` lives in one record). The over-cap waiver cross-checks its
  window against `# breach` exactly as today and takes `end` from the `# window-record` line of
  the same context block; in-phase waivers go through `--waive --round=<run-key>` (D-J) and need
  no artefact. `# window-record` also serves D-B's corroboration of `end`.
- The run marker gains `end=<40hex>` so the transcriber can corroborate (D-B).
- **`GIT_INDEX_FILE` scope** (`b-` FR4): the helper is a child process of the caller; setting
  it in the helper's `%ENV` confines it to that process and its children. Every git call inside
  the helper is meant to see the private index. No change.
- **Keepalive** (`b-` FR1, departs from 276 D2): `update-ref refs/cwf/<task>/<run-key> <tree>`
  per emitted end, list-form argv, both components validated (task number digits/dots; run key
  `\A$RUN_KEY_ATOM\z`). Never read back by name. **A failed `update-ref` is a warning plus an
  in-band `# note keepalive-failed`**, not an exit: its only consequence is that the tree may
  later be pruned, which step 0 reads as `tree-absent` and widens.

### D-B — The round record: written per round by the transcriber that already runs per round (departs from 276 D1's carrier)

- **Carrier**: a `round` file in the preserved run directory,
  `<task>/changeset-reviews/<phase>/<run-key>/round`, written and staged by
  `review-report-preserve` on **every** changeset round, including an all-`no findings` one.
- **Content, all inside the digest**: `task <n> phase <x>`, `start <40hex tree>`,
  `end <40hex tree>`, one `lens <name> <state>` line per launched lens, `digest <12hex>` via
  `record_digest($identity, \@lines)` with the `task <n> phase <x>` identity (276 D1's digest
  reuse). `record_digest` is `_disposition_digest`'s primitive **lifted** into
  `CWF::ArtefactHelpers` — one digest, renamed and moved, not a second one; the disposition
  record, this `round` file, D-I's plan record and D-J's `resolutions` file all use it.
- **Lens states come from the classifier, not the wf file.** `review-report-preserve` already
  calls `CWF::SecurityReview::classify_dir` — the same library function
  `security-review-classify` wraps — over the round's reports, and passes that result to the
  `round` write; `CWF::ReportPreserve` never calls the classifier itself (that import would
  close a cycle with `CWF::SecurityReview`). The `round` file
  is therefore the round's verdict, bound to its own end, and the wf file's prose cannot
  attach one round's verdicts to another round's end.
- **Why this carrier**: `review-report-preserve` already runs once per round, is marker-driven
  and deterministic, already writes and stages into the task tree, and is already allowlisted.
  No new always-run route; the allowlist seed is unchanged.
- **Transcription, never production**: `end` comes from the run marker, corroborated against
  the `# window-record` of the changeset artefact the marker names; mismatch or absence ⇒ no
  `round` file and a named cause, while lens reports are still preserved.
- **The wf file names its round**: the exec skills record `Run key: \`<run-key>\`` **in the
  same Step 8b write as the lens states** (not at Step 8a), copied from
  `review-report-preserve`'s summary. Parsed by a sibling of `plan_review_header_get` that
  shares its line parse (backtick stripping; "no line" distinct from "unreadable key"),
  validated against `\A$RUN_KEY_ATOM\z` before any path is built, resolved under the task tree
  with symlinks refused.
- **Consistency checks** (all fail to "unusable"): the `round` file's `phase` equals the wf
  file's letter; its `lens` lines equal the wf file's recorded states; every `Report:`
  pointer's run-key segment equals the `Run key:` line.
- **A usable round is also a corroborated one.** Every `findings` or `error` lens in the round
  must pass `_lens_corroborated` (Task 274: the pointer resolves to a preserved report of this
  task, under its reviews tree, at a well-formed run key). Otherwise the round is unusable,
  `reports-uncorroborated`. The consistency checks prove the record agrees with the wf file;
  they do not prove the evidence exists, and an end must not be credited over findings whose
  reports were never kept. It applies wherever "usable `round`" appears: D-C's `mark` and
  `gate` sets alike, so fail wide, never narrow. **It changes closure in `f-`/`g-`:** D-E
  step 2 refuses `round-end-unusable`, where Task 274's rule let an uncorroborated lens close
  PARTIAL and only stalled the anchor. The recovery is the one Task 274 already names: re-run
  `review-report-preserve`, or run a new round. `security-review.md` § "What a refusal
  actually costs" is revised in 302.4 to say so.
  *(Amended after 302.2's `f-` review, owner-approved 2026-10-10: a reviewer found that
  `round_record_of_wf` verifies without the pointers existing.)*

### D-C — Ends and starts: one function, two acceptance sets (adopts 276 D4/D6)

- `latest_end(records, task, phase, accept)` in `CWF::TaskState` is the **only** owner of the
  tip rule. It walks this task's wf files from the current letter backwards (≤10 files, one
  record each — NFR1), collects candidate ends, applies 276 D6's tip rule (the end that is no
  other candidate's start; ambiguous ⇒ `end-ambiguous`), and returns the first letter's tip.
  Pure: no git, no worktree (NFR3); the helper supplies records and probe results.
- `accept => 'mark'` (window start, step 0): a usable `round` file whose lens lines make it a
  terminal review round; or a verified waiver with an `end`. Every decline falls through to
  steps 1–3 unchanged and is named in `# anchor`; a narrowed window emits `# credited`.
- `accept => 'gate'` (D-E): the above, **plus** a usable `round` file of a PARTIAL round (≥1
  lens ran). Restricted to the current letter. No phase rule lives here: `g-`'s
  terminal-only rule is the D-J clause's (`round-not-terminal`).
- Within one phase a fix round's start is therefore the previous terminal round's end — the
  fix-only window `b-` FR9 relies on — and a later waiver's end becomes the tip, so a waiver
  unblocks the gate with no special case.

### D-D — Waivers carry an end (adopts 276 D7 and Interface Design)

- The `window` line gains `end <40hex> kind waived [reason <token>]`; `--from-changeset` is
  mandatory whenever `end` is present; the cross-check is prefix equality through `end`.
- Only the owner waives (`b-` FR7a): no route writes a waiver automatically.

### D-E — The in-phase gate is a `closure_refusal` clause that asks the producer (new; `b-` FR8)

- **Clause**, `f` and `g` only, after the existing clauses:
  1. `_judge_round` gives EVIDENCE_FREE or NONE ⇒ nothing added (existing clauses govern).
  2. `latest_end(accept => 'gate')` gives no usable end for this letter ⇒ refuse
     `REFUSAL_ROUND_END_UNUSABLE`. A deleted, edited or uncorroborated `round` file therefore
     **refuses**; it cannot open the gate.
  3. Run the probe from that end; non-zero exit, a signal, or stdout outside the probe grammar
     ⇒ refuse `REFUSAL_POST_ROUND_PROBE_FAILED`.
  4. Probe count > 0 ⇒ refuse `REFUSAL_POST_ROUND_CHANGE`.
- Both entry points (`cwf-checkpoint-commit`, `cwf-set-status`) already call `closure_refusal`
  before writing the status and exit 4. The `closure_refusal` POD's claim that the
  `cwf-set-status` path "spawns no git" is revised.
- **The probe**: `security-review-changeset --probe --wf-step=<step> --from-end=<40hex>`. Same
  window computation; no `.out`, marker, ref or halt. It measures **two** sides against the
  end, under the changeset's own membership and exclusion rules:
  - the worktree (what the next round would see), and
  - the live index (what the checkpoint commits), excluding the wf file and the review
    directories that `cwf-checkpoint-commit` stages from the worktree itself.

  Either side non-empty ⇒ count > 0. This closes the staged-then-edited case: content staged
  at one state and reviewed at another cannot be committed unseen.
- **Spawning**: follows `CWF::SecurityReview::classify_message` — helper resolved relative to
  the module (test-overridable), list-form `exec`, `POSIX::_exit` in the child, status decoded
  for signals as well as exit codes. **One inversion, stated**: that precedent returns a
  fail-open sentinel when its helper is unreachable; the probe **refuses**.
- **The review-record mask** (`b-` FR8's bounded exemption) is one function,
  `review_record_masked($content, $letter)` in `CWF::TaskState`, used by the probe (both sides
  of the `--wf-step` file) and by D-I, with one hash wrapper `review_record_masked_hash` both
  call. It **deletes** (never blanks) the **parsed record lines**, plus the blank separator
  lines that bound each: the `**State**:` line and the qualifier line beneath it
  (`<token>: <reason>`), and the `Summary:` and `Report:` lines, of the phase's lens sections
  (lens set from `%PHASE_LENS_OVERRIDE`); the `Run key:` and `Plan revision reviewed:` lines
  of every `## Plan Review — <type>` block; the exec `Run key:` line (D-B); the Task
  Reference's `Reviewers launched` and `Review Anchor` lines; the disposition block as
  `_disposition_locate` bounds it; and the `**Status**:` line. **It also deletes the
  headings the round adds**: the phase's own lens headings and every `## Plan Review — <type>`
  heading, unconditionally — never any other heading. Located with `CWF::TaskState`'s own
  parsers (fence-aware); a duplicated heading or a section inside a fence is not masked.
  Everything else in the file — prose or a new `###` under a lens or plan-review heading,
  `**Next Action**:`, `## Actual Results` — counts. Deleting rather than blanking, headings
  included, makes a file with no record and the same file with its record hash equal: the
  templates carry no review sections, so a mask that kept the headings would see every first
  round as a post-round change. The skill tells the author to finish non-record wf content
  **before** Step 8.
  *(Amended at 302.2's `d-` review, owner-approved 2026-10-10: headings, qualifier lines and
  the exec `Run key:` line were added to the masked set; "headings stay" contradicted TC-2.12.)*
- **Superseded plan-review blocks are no longer kept.** A re-run replaces the block wholesale
  (`plan-review.md` already prescribes that); the preserved run directories are the evidence
  of earlier rounds. A kept superseded block, or round-history prose inside a block, is
  post-round content and counts. `plan-review.md` drops its "retain as evidence" allowance in
  302.4, when the gate that reads the mask lands.
- **What masking the headings obliges the clauses to check.** With the headings and the exec
  `Run key:` masked, a lens section fabricated after the round, or a `Run key:` repointed at
  an older round, is invisible to the hash. So every clause that relies on the mask (D-E for
  `f`/`g`, D-I for `d`) also requires that the wf file's run key names the **latest**
  `phase_round_records` entry and that `round_record_of_wf` verifies it, which compares the
  record's lens set with the `Reviewers launched` roster. Failing either refuses
  `round-end-unusable`.
- **`BACKLOG.md` in the probe**: entries whose UIDs the latest round's `resolutions` file
  names as `backlog` are masked out of `BACKLOG.md` (located by `CWF::Backlog`), so
  backlogging a finding is not itself a post-round change. Any other `BACKLOG.md` edit counts.
- *(Amended at 302.4's `d-`, owner-approved 2026-10-11 — see 302.4 `d-` Decisions 1–4.
  The probe takes no `--from-end`: it resolves the gate's end itself, with step 0's own
  record builder (`latest_end(accept => 'gate')`, which walks earlier letters only for the
  current letter's mark), so its grammar is `--probe --wf-step=<step> --task-num=<n>` and
  `post-round files <n> worktree <n> index <n>` or `end-unusable <token>`. The mask hides
  free-text record lines only in a strict form. The index side counts a path only when its
  entry differs from `HEAD` and from the end.)*
- **Refusal messages** (`b-` NFR2) name phase, reason and route:
  - `post-round-change` — re-run Step 8 (fix round), or the owner waives (`--waive
    --round=<run-key>`, D-J).
  - `round-end-unusable` — re-run Step 8; the new round writes a usable record.
  - `post-round-probe-failed` — fix the named cause (e.g. a clean filter, D-G) and retry, or
    the owner waives by run key.

### D-I — The `d-` gate: a masked plan identity in a plan round record (`b-` FR14)

- **Producer**: `plan-mechanical-check`, which already computes the reviewed-bytes identity at
  the plan-review run boundary. For plan type `implementation` it also computes
  `masked = sha256(review_record_masked(<plan file>, 'd'))` (D-E's one masking function) and
  writes it to the run marker as `masked=<64hex>`.
- **Transcriber**: `review-report-preserve --family=plan` writes
  `plan-reviews/implementation/<run-key>/round` every round, all-`no findings` included:
  `task <n> phase d`, `masked <64hex>` (from the marker), one `lens <name> <state>` line per
  launched lens (`classify_dir`), `digest <12hex>` (`record_digest`, D-B). No blob, tree, ref
  or end: the comparison is hash-to-hash over one file.
- **Enumeration — one owner**: `phase_round_records($task_dir, $family, $letter)` in
  `CWF::TaskState` lists the phase's preserved run directories in epoch order and returns, for
  each, the verified record or the reason it is unusable (missing, digest, phase, lens
  mismatch, symlink). Every site that needs "latest" or "count" — this clause, D-E, D-J's
  clause and third-round stop, `cwf-record-finding-resolution` — takes it from here.
- **Clause** (`closure_refusal`, letter `d`):
  1. `phase_round_records` returns **no run directory** ⇒ nothing added. A run directory with
     a missing or unusable `round` file is **not** this case.
  2. The latest run directory's record must verify, the last plan-review block's `Run key:`
     (`plan_review_header_get`) must name it, and its lens lines must equal the block's
     states — else refuse `round-end-unusable`. A deleted `round` file, a deleted block, and a
     stale `Run key:` all land here.
  3. `sha256(review_record_masked(current file, 'd'))` ≠ the record's `masked` ⇒ refuse
     `post-round-change`.
- The `Plan revision reviewed:` line is never read by the clause.

### D-J — Finding resolution and the third-round stop, `d-` and `g-` (`b-` FR15)

**Principle (owner, 2026-10-08): the process is deterministic, the judgement is not.** The
gating is code that reads recorded flags; a judgement's only output is the flag it sets. The
agent never satisfies the gate by writing prose, so it has nothing to improvise.

- **Per-finding resolution flags**, set by one helper, `cwf-record-finding-resolution
  --task-num=<n> --phase=<d|g> --run-key=<key> --lens=<lens> --finding=<label>
  --resolution=<applied|backlog|raised> [--backlog-uid=<UID>]`. `--run-key` is checked against
  `\A$RUN_KEY_ATOM\z` before any path is built and must be the latest round per
  `phase_round_records`; the lens must be in that round's lens lines; a `backlog` UID must exist
  (`CWF::Backlog`). It writes a digest-bound `resolutions` file in the round's preserved run
  directory, one line per (lens, sha12 of label): recording the same finding again **replaces**
  its line, and the reader refuses a file with duplicate keys. No `--note-file`: the why goes in
  the free-text `# Author Response` block, which the gate never reads. With `raised`, it prints
  `ask-user` / `owner-choice: <reason>` (D-J's stop).
- **The owner's choice — one unseeded route for both answers**, both `d-` and `g-`:
  `cwf-record-code-review-disposition --round=<run-key>` with `--waive` or with a new
  `--re-review`. Neither is seeded (the seed stays `--halt:*`), so each is a permission
  prompt. `--round` is checked against `$RUN_KEY_ATOM` and must be the phase's latest round; the
  record names `round <run-key>` and binds to the round record's digest, so a waiver matches a
  round by run key, never by recency. `--waive --round` replaces D-D's `--from-changeset` path
  for the in-phase gate in both phases, so a waiver needs no `.out` artefact. The `d-`
  record's heading is `## Plan Review — Owner Choice (Waived|Re-review)`, not the changeset
  heading; the `g-` record keeps `## Changeset Review — Code (…)`. Both are masked
  (`_disposition_locate` generalised to the two headings).
- *(Amended at 302.4's `d-`, owner-approved 2026-10-11 — see 302.4 `d-` Decisions 3–4. An
  in-phase waiver records `round <key> digest-of-round <12hex>`; its start and end are
  looked up from that round's record, never copied. Owner records chain: Waived and
  Re-review may replace a verified waiver, re-review or discharge, and a superseded waiver
  keeps its ends (or its key and digest). A Re-review may name an unusable newest run
  directory. `control` calls the D-J check directly, not `closure_refusal`.)*
- **What the gate checks** (clause, letters `d` and `g`, after D-E/D-I), on the latest round:
  - `g-` only: every launched lens terminal, else refuse `round-not-terminal`.
  - Every lens whose state is `findings` has at least one flag in a verifying `resolutions`
    file, and every flag is `backlog` with its UID present — or a verified `Waived` owner
    record names this round. Otherwise refuse `finding-unresolved`. An `applied` flag on the
    latest round is a post-round change, which D-E/D-I refuse first; `raised` never resolves.
- **The third-round stop**: the run-boundary helpers (`plan-mechanical-check` for `d-`,
  `security-review-changeset` for `g-`, **review-opening runs only** — `--probe` is never
  stopped) count **terminal** rounds from `phase_round_records`, with every **unusable** run
  directory counted as a round, so a damaged record pushes towards asking, never away. At two
  or more, opening another round refuses `third-round-needs-owner` unless a verified
  `Re-review` owner record names the latest round. The check reads a record, never a flag.
- **The judgements, and the flags they set**:
  - "does the issue derive directly from a task requirement?" → `applied` (fix; the next round
    reviews it) or, if not and clearly out of scope, `backlog` (after `backlog-manager` creates
    the entry), or, if not and not clearly out of scope, `raised`.
  - the owner's answer → the `Waived` or `Re-review` owner record.
- **The stop the skill follows comes from code**, never from the skill's own reading:
  `workflow-manager control` keeps its two-line contract (line 1 `ask-user` | `continue`, line
  2 the message). For `d-`/`g-` it calls `closure_refusal` and maps `finding-unresolved`,
  `round-not-terminal` and `third-round-needs-owner` to `ask-user` / `owner-choice: waive or
  re-review (<class>)`; it re-derives nothing. If `closure_refusal` dies or a record cannot be
  read, it prints `ask-user` with the error — never `continue`.
- **Seeding** (amends `b-` NFR4's "no new always-run disposition route"):
  `cwf-record-finding-resolution` **is** seeded. It records the author's judgement, which the
  owner accepted as a risk (FR15); it cannot record an owner answer. Both owner answers stay
  on the unseeded route.
- **Permission mode** (constraint): "a permission prompt is the owner's act" holds only in a
  mode that prompts. Under an auto-approving classifier or bypass mode, an owner record shows a
  route was taken, not who took it. D-H's audit lists every owner record so the owner can check
  them after the fact.
- **Not checked mechanically**: whether a finding derives from a task requirement, and whether
  there is one flag per finding. Both are accepted risks (`b-` FR15); D-H lists every round's
  flags.

### D-F — The fix round is an ordinary round (`b-` FR9)

- Re-running Step 8 **is** the fix round: D-C makes its window the fix, the MAP is the phase's
  (`%PHASE_LENS_OVERRIDE`), the cap is the normal cap. A fix round that halts or returns
  `findings` leaves D-E refusing while a later change remains.
- Skill text: finish wf prose, run Step 8, apply fixes, run Step 8 again; the gate refuses
  otherwise. Prose explains; the gate enforces.

### D-G — Content identity under `.gitattributes` (settles 276 D2's open question; departs)

- **Decision**: the end tree is git's **committable** representation — built with `git add` as
  a commit would be, so built-in `text`/`eol` normalisation applies exactly as it applies to
  the checkpoint commit. A normalisation hides the same bytes from the diff, the tree and the
  commit, so nothing reaches history that the reviewer could not have been shown.
- **Refused, narrowly**: before the **first** `git add` into the private index (including the
  existing untracked staging), `git check-attr -z filter` over the window's paths; if any path
  names a driver with `filter.<driver>.clean` or `.process` configured, exit 1
  `clean-filter-configured`, naming the path and driver. `git config` exit 1 means "not
  configured", never an error. A globally installed driver no path uses (e.g. git-lfs on a
  repo without LFS paths) therefore does not refuse.
- **Why not neutralise**: `--attr-source`/`GIT_ATTR_SOURCE` need git ≥ 2.42, and neutralising
  would make the tree differ from what the checkpoint commits.

### D-H — Sweep and audit (adopts 276 D9; `b-` FR1, FR11)

- The `j-` checkpoint deletes `refs/cwf/<task>/*` **after** its commit; the retrospective's
  audit runs before it. After the sweep, records still parse; a `round` whose tree no longer
  resolves reports as `swept`, never as an error.
- `status-aggregator-v2.1`'s per-phase walk gains the phase's round (run key, kind
  `reviewed`/`partial`, lines in its window) beside the disposition; unusable `round` files land
  in an `unverified` bucket with their reason. For `d-` and `g-` it also lists every round's
  resolution flags and every owner record (`Waived`, `Re-review`), so owner choices taken in a
  non-prompting permission mode can be checked after the fact.
- *(Amended at 302.5's `f-`, from its `d-` Decisions 2–4 and 6.)*
  - **Where the sweep runs**: `checkpoints-branch-manager create` (§ 10.1), not the `j-`
    checkpoint, which `git commit -F` makes. It sweeps only when the task's own `j-` reads
    `Finished` and its tree is committed, so the order is enforced in code; `sweep` is the
    gated repair. It deletes `refs/cwf/<task>/` and its descendants' (`ref_in_task`).
  - **Swept content is a per-task fact, not a per-round marker** (owner decision, round 11):
    the walk prints `keepalive refs: none | N kept`. `a-` and `e-` TC-5.1's "one swept round"
    is met by `keepalive refs: none` on a task whose `j-` is `Finished`.
  - **No line count per round**: a round shows its key and shape (`terminal`, `partial`,
    `evidence-free`). Flags print as counts with backlog UIDs, on the round the gate owes a
    record for.
  - **FR13's three entries retire under 302**, not under 302.5, so the parent's `j-`
    completes one CHANGELOG entry.
  - Owner decisions at 302.5's `d-` also kept the old-value guard on deletes (symrefs first)
    and added no shape check on listed ref lines.

### D-K — A plan fix round finds its previous round without a commit (`b-` FR16)

*(Amended at 302.6's `c-`, owner decisions 2026-10-13: **superseded, not built as written**.
302.6 was re-scoped. For tasks in wf-file format v2.2, its `c-` replaces this decision and
widen D-E, D-I and D-J: every review, plan or exec, is a changeset review with the same window
start and end, keepalive ref, round record, diff, previous-round input, closure rules and a
configurable round limit (default 3), and plan and exec phase files share one review-block
format. D-E, D-I and D-J above stay the rules for v2.1 tasks, this one included, through a path
302.6 deprecates. The text below is kept as the record of what was planned at 302.5's `d-`.)*

*(Added at 302.5's `d-`, owner decision 2026-10-12: 302.5's `d-` ran 21 review rounds; every fix round read as a first round, and about one finding in five reversed an earlier fix.)*

- **The previous round comes from the preserved runs, not from HEAD.** When the committed
  plan carries no `## Plan Review` block, `plan-round-resolve` takes the phase's newest
  preserved run directory whose `round` record verifies (`phase_round_records`, the reader
  302.2 built). The run key is constructed from that verified record, never taken from the
  plan file's text, so the provenance rule for run keys holds. HEAD's block, when present,
  stays the first source; the two must agree, or the input is `not supplied — <why>`.
- **The reviewed plan bytes are kept with the round.** The round's `Plan revision reviewed:`
  is a `git hash-object` id of bytes that are never written to the object store, so no
  later diff can start from it. The run boundary (`plan-mechanical-check`) writes that blob
  (`hash-object -w`) and the round record names it; `plan_change_worktree` is then the diff
  from that blob to the plan as it is now. Without the blob, the input is
  `not supplied — previous revision not stored`, never a silent first round.
- **`none — first round` is claimed only with no preserved round at all.** This restores the
  invariant `plan-round-resolve`'s own comment states: a record that exists must not read as
  a benign first round.

## System Design

### Component Overview

| Component | Change | Subtask |
|---|---|---|
| `security-review-changeset` | end-tree build, tree-to-tree diff with `--no-ext-diff --no-textconv`, `# window-record`, `end=` in marker, keepalive ref, narrow clean-filter refusal | 302.1 |
| | step 0 via `latest_end`, `# credited`, decline reasons | 302.3 |
| | `--probe` (worktree + index sides, record mask) | 302.4 |
| `CWF::Common` / `CWF::ArtefactHelpers` | marker `end=`; ref-name builder | 302.1 |
| | `record_digest` lifted from `_disposition_digest` (no behaviour change) | 302.2 |
| `review-report-preserve` | digest-bound `round` file every round, lens states from `classify_dir` | 302.2 |
| `CWF::TaskState` | `round` file reader + consistency checks; `phase_round_records`; exec `Run key:` accessor (shares `plan_review_header_get`'s parse) | 302.2 |
| | `latest_end` (two acceptance sets); waiver `end`/`kind`/`reason` grammar | 302.3 (`latest_end`), 302.2 (grammar) |
| | `review_record_masked` (pure; needed by 302.2's `masked=` producer) | 302.2 |
| | `closure_refusal` clauses (D-E, D-I, D-J), refusal classes, POD revision | 302.4 |
| `cwf-record-code-review-disposition` | `--waive` takes `end` from `# window-record`; `# breach` cross-check unchanged | 302.2 |
| | `--round=<run-key>` with `--waive` or new `--re-review` (owner records, both phases; `--re-review` joins the exactly-one route set; `--round` refused with `--halt`) | 302.4 |
| `plan-mechanical-check` | `masked=` in the plan run marker (implementation only) | 302.2 |
| | third-round stop (reads a `Re-review` owner record) | 302.4 |
| `review-report-preserve` / `CWF::ReportPreserve` | plan-family `round` file for `d-` | 302.2 |
| `security-review-changeset` | third-round stop for `g-` (review-opening runs only) | 302.4 |
| `cwf-record-finding-resolution` (new helper, seeded) | records a judgement as a digest-bound flag | 302.4 |
| `workflow-manager control` | maps `closure_refusal` classes to `ask-user` (keeps its two-line contract) | 302.4 |
| skills `cwf-testing-exec`, `cwf-implementation-plan` | record flags via the helper; follow `control`'s line | 302.4 |
| exec skills | `Run key:` in Step 8b; finish prose before Step 8; fix-round instruction | 302.4 |
| `cwf-checkpoint-commit` | `j-` ref sweep | 302.5 |
| `status-aggregator-v2.1`, `retrospective-extras.md` | round roll-up, `unverified`, `swept` | 302.5 |
| `.cwf/docs/glossary.md`, `security-review.md` | FR12 terminology; ladder caveat; record legend | 302.5 (glossary); each subtask its own doc text |
| see 302.6's `c-` and `d-` | shared review rounds, format v2.2, the migration and the v2.1 deprecation (amended at 302.6's `c-`, replacing the two D-K rows) | 302.6 |

All hash-recorded files refresh in the commit that changes them.

### Data Flow

1. Author finishes wf prose. Step 8 prep runs the producer: start from `latest_end(mark)` else
   steps 1–3; end tree built; `.out` carries `# window-record`; marker carries `end=`; ref
   written.
2. Reviewers run; `review-report-preserve` writes the `round` file with classifier lens states;
   Step 8b records lens states and `Run key:` together.
3. The author applies fixes.
4. Closure → `closure_refusal` → `latest_end(gate)` → probe (worktree + index) → count > 0 ⇒
   refuse.
5. Step 8 again: start = the first round's end (if terminal) ⇒ window = the fix.
6. Closure → probe count 0 ⇒ status written, checkpoint, anchor advanced as today.

## Interface Design

```text
.out context block (new / changed records)
# window-record window <40hex start> phase <x> production <n> cap <n> files <n> end <40hex>
# breach window <40hex start> phase <x> production <n> cap <n> files <n>     (unchanged)
# credited <tree12> <reviewed|waived> from task <n> phase <x> <n> files <n> lines
# credited none <reason>
# note keepalive-failed

run marker (scratch)   … rev=<40hex>\nend=<40hex>\n
round file             task <n> phase <x>\nstart <40hex>\nend <40hex>\n
                       lens <name> <state>\n…\ndigest <12hex>\n
waiver window line     window … files <n> end <40hex> kind waived [reason <token>]
probe                  security-review-changeset --probe --wf-step=<step> --from-end=<40hex>
                       stdout: post-round <n> files <n> worktree <n> index <n>    exit 0 | 1
keepalive ref          refs/cwf/<task-num>/<run-key>  →  <end tree>
```

FR8/FR14/FR15 gate refusal classes (completing `b-` NFR5's closed set): `post-round-change`,
`round-end-unusable`, `post-round-probe-failed`, `round-not-terminal`, `finding-unresolved`.
Run-boundary refusal: `third-round-needs-owner`. Producer reasons added:
`clean-filter-configured` (refusal), `keepalive-failed` (note).

```text
plan run marker      … rev=<40hex>\nmasked=<64hex>\n                (implementation only)
plan round file      task <n> phase d\nmasked <64hex>\nlens <name> <state>\n…\ndigest <12hex>\n
resolutions file     task <n> phase <x> run <run-key>\n
                     finding <lens> <label-sha12> applied|backlog <UID>|raised\n…\ndigest <12hex>\n
record a judgement   cwf-record-finding-resolution --task-num=<n> --phase=<d|g> --run-key=<key>
                       --lens=<lens> --finding=<label> --resolution=<…> [--backlog-uid=<UID>]
stop decision        workflow-manager control …  → line 1: ask-user | continue
                                                    line 2: owner-choice: waive or re-review (<class>)
owner choice         cwf-record-code-review-disposition --round=<run-key> --waive  --reason=…
                     cwf-record-code-review-disposition --round=<run-key> --re-review
                     (unseeded; d- heading `## Plan Review — Owner Choice (Waived|Re-review)`,
                      g- heading `## Changeset Review — Code (Waived|Re-review)`)
```

## Constraints
- Perl core only; `-z` throughout; scratch via `CWF::Common::scratch_dir`.
- Allowlist: owner answers (`--waive`, `--re-review`) stay unseeded; the disposition seed stays
  `--halt:*`. `cwf-record-finding-resolution` is seeded (judgement, accepted risk — D-J).
  `--probe` rides the existing `security-review-changeset:*` grant; it is read-only. Owner
  routes are owner acts **only in a permission mode that prompts** (D-J).
- The digest is detection, not prevention (owner decision, `b-` NFR4). The `round` file's lens
  lines raise the cost of pairing verdicts with ends; they do not authenticate them.
- No `git write-tree` outside `security-review-changeset` (276 D1).

## Decomposition Check
- [x] **Time**: >1 week — yes.
- [ ] **People**: no.
- [x] **Complexity**: five concerns — yes.
- [x] **Risk**: silent narrowing — yes.
- [x] **Independence**: yes; order 302.1 → 302.2 → 302.3 → 302.4 → 302.5 → 302.6 (302.3 reads
      302.2's records; 302.4 needs `latest_end` and the round reader; 302.6, added at 302.5's
      `d-`, needs 302.2's round reader).

Subtasks as decided at `a-`; the component table assigns every change to one.

## Validation
- [ ] Design review completed
- [ ] Every `b-` FR/NFR traced: D-A → FR1–FR4; D-B/D-D → FR6, FR7, FR7a; D-C → FR5;
      D-E/D-F → FR8, FR9; D-I → FR14; D-J → FR15; D-H → FR11; FR12/FR13 → 302.5; D-K → FR16

## Plan Review — design

Plan revision reviewed: `c63411a33ad9e7fdeed2170b81e1219c116cba82`
Run key: `c63411a33ad9-1791448553`

Round 2. Round 1 (`6771e465dd87-1791443758`) is superseded; its reports stay in its run
directory with their Author Responses.

### Improvements Review

**State**: findings

Summary: the stop-and-ask-owner decision is re-derived in a new workflow-manager control reader where the resolution helper and the gate refusals already emit it; round-record enumeration (latest, count) has no single owner across six sites; the testing-phase partial-round rule is a phase branch inside the tip-rule function that refuses with a misleading reason

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/design/c63411a33ad9-1791448553/improvements.md`

### Misalignment Review

**State**: findings

Summary: "latest round" is defined once but used with three meanings (any-lens, g- terminal-only, d- greatest-epoch); round-file digest is named both _disposition_digest and an undeclared record_digest; workflow-manager control's new ask-owner: token breaks its action/message output contract and duplicates ask-user; d- waiver reuses the changeset disposition heading in a plan file and the d- mask omits it

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/design/c63411a33ad9-1791448553/misalignment.md`

### Robustness Review

**State**: findings

Summary: backlogging a testing-phase finding edits BACKLOG.md, which the post-round probe counts, so "all backlogged closes" cannot hold; the plan masked hash blanks rather than deletes the review block and ignores a kept superseded block; the two-round stop also blocks the artefact run a testing-phase waiver needs

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/design/c63411a33ad9-1791448553/robustness.md`

### Security Review

**State**: findings

Summary: the owner-only third-round flag is auto-approved by the existing helper-wide allow rules, so the agent can loop past two rounds unasked; the implementation-plan mask exempts the whole plan-review block, so content inserted there closes unread; deleting the plan round file disables that gate and a tampered record lowers the round count; new run-key and note-file arguments lack stated path validation

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/design/c63411a33ad9-1791448553/security.md`

### Best-Practice Review

**State**: findings

Summary: owner-only waiver and third-round re-review rely on an unallowlisted command raising a permission prompt, which auto or bypass permission modes skip; the design should state that dependency as a constraint

Report: `implementation-guide/302-feature-re-review-reviewer-driven-fixes-in-exec-phases/plan-reviews/design/c63411a33ad9-1791448553/best-practice.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Implemented as designed for v2.1 (D-E, D-I, D-J unchanged); D-K replaced by 302.6's D0–D13 for v2.2.

## Lessons Learned
None new; see j-.
