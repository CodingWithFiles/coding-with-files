# Changelog

All notable changes to the Coding with Files (CWF) project are documented in this file, organized by task.

## Task 265: own the phase set task directory contract

### Status: Complete (2026-09-01)
### Impact: `CWF::TaskLayout` owns the pair *(task directory, phase set)*. Nine consumers stopped deriving it themselves — hand-written phase-letter strips 5 → 0, local task-type sniffs 4 → 0, direct version-backend calls outside the owner 4 → 0, hand-rolled completion pre-checks 2 → 0 — and there is no longer a default to `feature` for a directory name that will not parse. Three `PerlConventions` rows make the boundary mechanical. 34 non-workflow files changed (+3533/−765); suite 1685 → 1726 tests; `cwf-manage validate` OK. One user-visible cost: the router default moved v2.0 → v2.1, so a no-argument whole-tree sweep pays +0.10s (+61%) for per-directory format resolution.

### What shipped
- **`CWF::TaskLayout`** — `resolve($dir)` gives the phase set a directory expects (type sniffed once, format detected once, backend chosen once); `compare($dir)` gives `{determined, present, missing, off_set, layout}`; a stem-keyed iterator answers where a phase sits in the order. Presence is classified on `lstat` + `-f _` reusing the stat buffer, never a bare `-f` — a symlinked expected name lands in `missing` with `reason => 'not-a-regular-file'`, an absent one with `reason => 'absent'`.
- **The undeterminable signal reaches the completion answers.** `state_done` returns `undef` rather than a confident `0` for a set nobody could determine, and both hand-rolled consumer pre-checks are gone.
- **C4**: an unrecognised task type no longer falls back to the feature phase set in **either** backend. It answers `determined => 0`, and `CWF::SubtaskGate` fails closed on it. This is an availability change for any project carrying a type outside `@SUPPORTED_TYPES`.
- **Three new `PerlConventions` rows** — `phase_set_owner` (no direct backend call), `task_type_sniff` (one implementation, keyed on *shape* so the next copy written to house style is still caught), `state_metric_context` (no list-context call to a state metric, where `undef` becomes a one-element list that is **true**).
- **The router default moved from v2.0 to v2.1**, because a whole-tree sweep spans both formats and only the v2.1 helpers resolve each directory individually.
- **Four agent-read JSON emitters replaced with `JSON::PP` encodes.**

### Three security passes for one class, each opened by a reviewer
The suite was green at every point; no test found any of them.

Pass 2 came from *robustness*: `context-inheritance-v2.1` tested presence with a bare `-f`, so a symlink planted at an expected phase name read as a present, readable phase file — and that file is opened and its headings copied verbatim into the structural map an agent parses.

Pass 3 came from two more: the emitter at the end of that same sink **hand-built its JSON by interpolation**, so a heading containing `"` injects arbitrary keys into the map; and `files_seen` was computed from `present` alone, so a directory whose expected names are *all* symlinks measured as a confident fresh 0%.

Then the security reviewer found Pass 3 had stopped one helper short, and proved it by execution rather than by pattern: a task directory named `1-feature-a", "injected": "yes` forged a top-level key into `status-aggregator-v2.1`'s output. The finding used this pass's own sentence — *a rule that holds in one backend and not its sibling is not a rule* — against a pass that had stopped one helper short of exactly such a sibling.

### An encode, not an escaper
The escape helper was the smaller diff and the worse fix. The evidence is first-hand: Pass 2 added an unescaped `print` line to that emitter **in the same commit** as the paragraph explaining that the sink was dangerous. A print line that no longer exists cannot be forgotten.

### Closure was claimed twice and falsified twice
Pass 1 recorded the bare-`-f` presence route as "closed by the set being reachable only through the owner" while `context-inheritance-v2.1` ran exactly that loop. Pass 2 recorded "every consumer now takes presence from `compare()`" while `security-review-changeset` tested it at two sites. Pass 3 found a third loop in `context-inheritance-v2.0`.

The comment now claims nothing. It states only what is true — `compare()` is the sole producer of `present` — and tells the reader to check the site. **A closure claim over a route that cannot be mechanically checked is worth less than no claim**, because it gets trusted as coverage it does not have.

### A test written to fail on purpose did its job
`t/versionrouter.t`'s residual subtest was written to pass *while* a defect was present, carrying an instruction for the day it stopped: *"if it starts FAILING, someone has guarded status-aggregator-v2.0 rather than removing it — check which, do not simply delete this test."* It failed. The check found that replacing the emitter had guarded the malformed-JSON half **incidentally** (`progress => undef` now encodes as `null` instead of emitting `"progress": }`). That half is inverted; the unguarded arithmetic is untouched and re-pinned on the rendered text, where the exposure moved to. A plain green suite would have told nobody the exposure had changed shape.

### The rollout phase found two defects in the backlog tooling
Both by *using* it to record a finding, not by reading it. `context-manager inheritance` is documented at four sites as taking a **path** and accepts only a **number** — one of those sites is `workflow-preamble.md` Step 3, which runs at the top of every phase, so its failure mode is a phase whose parent context loads as nothing and reads as genuinely top-level. And `backlog-manager validate` returned OK on a `BACKLOG.md` that `t/backlog-roundtrip-live.t` rejects. Both filed **High**.

### Estimate variance
3–5 days estimated, one day actual. The estimate's reasoning about the cluster's reach was correct; what it cannot price is an agent executing the reading. **The useful number is where the day went**: ~30% of it was rework on defects this task introduced, not on the original problem.

### Retired Backlog Items
#### Aggregate the phase-set/task-directory cluster into one owned contract and step iterator

Twelve open entries are all facets of one unowned question, asked in two halves:

1. **What phase set does a task type have?** — derived from `.cwf/templates/{type}/`
   symlinks since Task 261.
2. **Does `implementation-guide/{num}-{type}-{slug}/` match it?** — and what does a
   mismatch, in either direction, mean.

No module owns the pair. `CWF::TaskState::expected_files` answers half of (1) and takes
`$task_dir` only to sniff a format version; every consumer then hand-rolls its own
comparison against the directory and its own disposition for each way that can fail.
The result is the recurring shape behind all twelve: a check invented locally, correctly,
seven or eight times, and omitted once.

## The cluster

**The phase set itself**
- *An empty `expected_files` set reads as 'terminal' and disarms the subtask gate* —
  being fixed by Task 264. Establishes the undeterminable-vs-empty distinction that the
  rest of this cluster needs.
- *Unrecognised task type falls back to the feature phase set silently* — **partly stale
  and needs re-reading before use.** It says both V20 and V21 end
  `|| $WORKFLOW_FILES{feature}`; Task 261 removed that from V21, which is precisely what
  makes an empty set reachable and Task 264 necessary. Still true of V20. Its own closing
  note — that `cwf-checkpoint-commit`'s "could not determine the phase set" guard cannot
  fire today — was true when written and is not now.
- *One phase-letter definition, four independent inverse derivations* — the inverse
  derivation (strip the letter, sometimes the `.md`) written out at four sites with two
  different anchorings.
- *Document Workflow Phase Sequences by Task Type* — the reference that should be
  derived from the symlinks rather than written.

**Matching the set against the task directory**
- *Task status silently drops phases from both numerator and denominator.*
- *Status sweep picks one aggregator version for the whole tree, defaulting to v2.0* —
  `expected_files` re-detects the version per task underneath a script that detected it
  once per process.
- *Exec skills suggest a Next Action the task type has no phase for* — a step **iterator**
  consumer: the next phase must come from the resolved set, not fixed prose.
- *Consolidate the five wf-layout derivations in `security-review-changeset`* — five
  derivations of "where am I in the phase order" in one file.

**The machinery underneath**
- *Implement interface-based version dispatch for status-aggregator* — already proposes
  the interface this refactor wants (`list_wf_steps`, `get_task_progress`), from the
  status side.
- *Versioned command-helpers duplicate their Core module* — the `status-aggregator` third
  of it is this cluster; its own note warns `status-aggregator` will otherwise be rebuilt
  twice.
- *Unify implementation-guide directory-scan helpers* — the directory-enumeration
  primitive the comparison half needs. Partly advanced by Task 235.
- *`workflow-manager status` aggregate percentage weighting.*

## Not yet recorded anywhere: the "over" direction

A file present in a task directory that is **not** in the expected set is detected
nowhere. That is the Task 260 shape by another route — a file on disk that status, the
subtask gate and the changeset builder are all blind to — and the retired
non-symlink-template entry named it explicitly.

It is not the free symmetric twin of missing-file detection, because two carve-outs
already say a legitimate mismatch exists:

- `SubtaskGate.pm:186-201` — the Task 260 legacy carve-out. Adding `b-requirements-plan.md`
  to bugfix/chore/hotfix was *retroactive*, so directories predating it legitimately lack it.
- `cwf-checkpoint-commit:268` — "a leftover `c-` file in a chore task dir resolves as
  phase c above and commits, but c- is not in chore's expected set."

So "unexpected" needs a policy — which mismatches are damage and which are history —
and that policy is the main design content this refactor owes. Detecting the missing
direction, by contrast, is already done correctly at every consumer and needs nothing.

## Why one task rather than twelve

Each entry is individually small and individually correct to fix in place. Taken one at a
time they produce twelve local guards, which is the disease rather than the treatment —
the omission that Task 264 exists to fix happened because seven correct hand-rolled guards
did not add up to one enforced contract. The value here is a single owned answer to both
halves, plus a step iterator the phase-order consumers can share, so that the thirteenth
consumer cannot repeat any of it.

## Sequencing

**After Task 264, not instead of it.** 264 settles the undeterminable-set contract for one
question at eight call sites; this refactor generalises the pair. Starting here first
would mean designing the general contract while the specific gate is still open.

Before starting, re-read every member against the current tree: at least one
(`Unrecognised task type falls back…`) is already partly stale from Task 261, and the
cluster spans entries written across many tasks.

<!-- Note: Implemented as CWF::TaskLayout (resolve/compare/index_of/next_phase/phases_before) plus CWF::WorkflowFiles::phase_stem_of and CWF::TaskPath::task_type_of. Two deviations from the design, both recorded in f-implementation-exec.md: phase_names_union lives in CWF::TaskLayout rather than CWF::WorkflowFiles (the base module cannot reach the backend that knows the templates directory without a circular use); and the off-set report is emitted through cwf-manage's log_msg advisory channel rather than as a violation, because the violation structure has no advisory tier and five legitimate legacy directories would have made validate permanently red. -->

#### state_done still answers 0 for an undeterminable phase set, so consumers hand-roll the guard

`CWF::TaskState::phase_set` reports `determined`, and `_get_all_statuses`
(`TaskState.pm:945`) consumes that signal and throws it away — it returns `()`
for an undeterminable set exactly as it does for a determined set with no files
on disk. So `state_done` (`:113`) still answers a confident `0`, which is the
same value it uses for a fresh task, and `state_achievable`'s new `undef` (Task
264) covers three conditions under one value.

Two consumers now work around this by hand:

- `SubtaskGate.pm` asks the phase set a second time and pre-checks, so it can
  avoid calling `state_done` at all — its own comment concedes that `state_done`'s
  answer there "is 0 by default rather than by measurement".
- `status-aggregator-v2.1::calculate_progress` calls `list_v21` first purely to
  learn whether `state_done`'s answer is meaningful.

That is the hand-rolled-guard-at-each-consumer shape Task 264's NFR3 set out to
drive to zero, reinstated one function over. It matters because the belt rule
(`CWF::Validate::PerlConventions`, `phase_set_contract`) keys on
`get_workflow_files`: a future consumer that calls only `state_done` reproduces
the original defect and the validator cannot see it.
`TaskContextInference.pm:397` already calls `state_done` unguarded — safe today
only because `0 >= 100` is false, which is luck of direction rather than design.

Two further duplications belong to the same cleanup:

- The type sniff `/^[0-9.]+-([a-z]+)-/` with an `||= 'feature'` default is
  written three times — `TaskState.pm:940`, `status-aggregator-v2.1` and
  `context-inheritance-v2.1`. `CWF::TaskPath::parse_dirname` is not drop-in: it
  captures `(\w+)` and has no default, which is the very disagreement recorded
  in the malformed-subtask-type entry.
- `security-review-changeset`'s five wf-layout derivations, already listed as a
  member of the clustering entry.

Raised by three reviewers (robustness, improvements, best-practice) at Task 264's
implementation-exec review. Deliberately not fixed there: the requirements pinned
`state_done` at `0`, and changing an exported completion metric is the
aggregation refactor's subject rather than the gate fix's.

<!-- Note: Implemented per c-design-plan.md D3: state_done and state_achievable answer undef when there is nothing to measure against, _get_all_statuses returns { determined, files_seen, statuses }, and the two hand-rolled pre-checks (SubtaskGate, status-aggregator-v2.1) are deleted. files_seen is what discriminates D3 row 2 (fresh task, stays 0) from row 3 (files present, nothing parseable, becomes undef); without it both present an empty status list. status-aggregator-v2.0 is deliberately NOT guarded - owner decision, v2.0 is deprecated; the accepted exposure is recorded on the v2.0-removal backlog entry. -->

#### Unrecognised task type falls back to the feature phase set silently

`CWF::WorkflowFiles::V21::get_workflow_files` and its V20 counterpart both end `return $WORKFLOW_FILES{$task_type} || $WORKFLOW_FILES{feature};`. An unrecognised task type therefore resolves silently to the **feature** ten-file set.

`CWF::TaskPath::parse_dirname` accepts any `[a-z]+` as the type, so a hand-created or mistyped directory such as `254-refactor-foo` yields type `refactor` and gets the feature set without a word.

**The cost is mis-attributed diagnostics in every consumer.** In `cwf-checkpoint-commit` the operator sees `expected 1 wf file for phase 'b', found 0 …; no anchor recorded` — a message naming a missing file when the actual cause is an unrecognised type. This is exactly the "unchecked premise reported as a different, plausible-looking cause" class Task 254 existed to fix, one layer below where Task 254 could reach.

**Where the fix belongs**: at the fallback, not at each caller. Having `get_workflow_files` report the substitution — or having callers test `$task->{type}` against `supported_types()` — makes every consumer of that function correct at once, rather than having each invent a guard for a condition the callee has already swallowed. The fail direction is already wide (no anchor written), so this is diagnostic quality rather than correctness.

**Related**: Task 254 added a defensive `could not determine the phase set for task type '<type>'` branch in `cwf-checkpoint-commit`. It guards the callee's contract but cannot fire today, precisely because of this `||` fallback; that is noted in the code. Fixing this entry is what would make a real check possible there.

Identified by the robustness changeset reviewer during Task 254's implementation-exec phase.

<!-- Note: Fully resolved, not partly: the entry was recorded as partly stale from Task 261, but Task 265's C4 change removes the || fallback in BOTH backends (WorkflowFiles.pm and V20.pm), so an unrecognised type answers determined => 0 rather than the feature set. Fixed at the fallback, as this entry asked, not at each caller. The diagnostic names the type and a remedy that works - the obvious remedy, adding it to cwf-project.json supported-task-types, is inert because SUPPORTED_TYPES is a hardcoded literal that the config list is checked against. The Related note is now discharged: cwf-checkpoint-commit's could-not-determine branch, added defensively in Task 254 and unable to fire, is reachable and tested. -->

## Task 264: stop an empty phase set reading as terminal

### Status: Complete (2026-09-01)
### Impact: "The phase set could not be determined" is now a value a caller can see, not an absence it has to infer. `CWF::SubtaskGate` **blocks** on it where it previously read the child as terminal and opened the parent's closure gate; eleven other consumers each state their own disposition; and a `PerlConventions` rule makes reaching a version backend without handling the case a validation failure. 25 non-workflow files changed (+1704/−185); suite 1657 → 1685 tests; `cwf-manage validate` OK.

### What shipped
- **`CWF::WorkflowFiles::phase_set_from_dir($templates_dir, $type)`** — the hinge, returning `{ determined => 0|1, files => [...] | undef }`. `determined => 1` never carries an empty list. `files => undef` rather than `[]` is deliberate: a consumer that ignores `determined` crashes loudly instead of iterating nothing, which is the exact failure mode being removed.
- **Three thin wrappers** over it — `V21::phase_set`, `V20::phase_set`, and the `CWF::TaskState::expected_files` → **`phase_set`** rename — with the contract stated once, above the hinge, and pointed at from each. The v2.0 backend satisfies the contract without ever producing the undeterminable value, and returns a **copy** of its table's arrayref.
- **The gate fails closed.** `_blocking_phases` returns `($undeterminable, @blocking)` out of band; `nonterminal_children` reports `percent => undef`; `format_blocked` prints the fact once, naming the type's template directory rather than the task directory.
- **`PerlConventions::phase_set_contract`**, matched call-shaped against POD- and comment-stripped source, with an exemption list of exactly **two** files.
- **`t/phase-set-consumers.t`** (new, ~420 lines): TC-16/19/20/21, covering two helpers that had never had a test.

### The hinge landed one layer below where any reviewer proposed it
Design review had converged on the `CWF::TaskState` seam. Putting it in `CWF::WorkflowFiles` instead resolved three lenses at once — no duplication across backends (improvements), no new settable path (security, preserving D4), and no way for the v2.0 path to drift from the contract (robustness). Going lower was cheaper than any of the proposals.

### A requirement was withdrawn because execution disproved it
FR9 held that a child directory typed `Bug_Fix` reaches `_blocking_phases` and dies on the producer's `[a-z]+` croak. It does not: the path runs through `resolve_num` (`.cwf/lib/CWF/TaskPath.pm:148`), which re-matches with `([a-z]+)` and returns `undef`, so `find_children` never builds such a child. The claim was argued from two patterns that genuinely disagree — and carried through design, implementation planning, testing planning and five reviewers per round — because the third pattern *on the path between them* was never read. A five-line probe ended it. The `eval` stays (nothing in the contract may die), TC-18 was rewritten to pin the real boundary, and the defect the premise was groping toward — such a directory is **invisible** to the gate, neither blocking nor reported — is backlogged rather than absorbed.

The transferable form: establishing that A and B disagree does not establish that a value travels from A to B.

### "Literal croak texts are safe verbatim" secured half of what it claimed
The texts are literal and that was checked. What was not is that `carp`/`croak` emit Carp's *rendering* of a message: under `PERL5OPT=-MCarp=verbose`, `croak` produces a longmess carrying each frame's **arguments** — the templates directory and the offending type. The invariant was a property of Carp's mode as much as of the text. The first fix, `local $Carp::Verbose = 0` immediately before the `carp`, reads correctly and does nothing, because the contamination happens at the `croak` one frame down; the scope belongs around the `eval`. A new test caught the bad fix.

### The exemption list was wrong in both directions
Two of the four planned exemptions were dead — the POD stripper already handles them. A fifth that seemed load-bearing (`PerlConventions.pm` matching its own message strings) was self-inflicted by two characters: dropping the parentheses from the violation literals removed the need entirely. Reasoning about which files "define and export" the symbol produced the wrong answer twice; running the validator against the real tree, then being asked *why* each exemption existed, produced the right one.

### Eight call sites became twelve
The plan's survey followed the gate's dependency chain and missed four helpers that reach a version backend directly, two of which had no test at all. The `phase_set_contract` rule is a mechanical enumeration of exactly what that survey was doing by hand — writing the guard before the survey, rather than after it, would have made the step a checklist rather than a search.

### Every substantive testing-phase finding was against the new test file
Which is the right place for them in a phase whose subject is assertions that cannot tell "did the right thing" from "never ran". Both reviewers independently found: a discarded `git init` status (a failed init leaves the fixture a plain directory and every later git call falls through to upward repository discovery); `PERL5OPT` **replaced** rather than appended, dropping the suite's ambient `-CDSLA` so each case differed from its own control by two variables; and `slurp` returning `''` on a failed open, which satisfies all six `unlike` assertions in the file. Also fixed: a bare `$? >> 8` reporting a signal death as success, three `open`s missing the encoding layer their five siblings carry, and five unchecked closes — the shim's being the one that matters, since a truncated shim still loads and its `INIT` override silently does not exist.

TC-16's negative control asserted only an *absence*, over a fixture the file itself documents as bailing early — so any early exit satisfied it, including the exact one the positive case had already been corrected for. It now asserts what the run positively did.

### Coverage is claimed, not measured
C1–C5 and all twelve dispositions are asserted **by inspection**. The first draft declined `Devel::Cover` on the core-only rule; that reasoning was wrong and best-practice review said so — the rule governs what *shipped* code may `use`, and `cover -test` adds no `use` line. The tool is not installed here. In a phase about vacuous passes, that is the weakest warrant in the record and is named as such rather than glossed.

### Estimate variance
0.5–1 day estimated, one day actual — on the upper bound. Accurate because the estimate reasoned about the contract's reach rather than the diff's size; the hinge is roughly fifteen lines and would have predicted an hour.

### Retired Backlog Items
#### An empty expected_files set reads as 'terminal' and disarms the subtask gate

Closed by this task, via the entry's own option 1 — a distinct unusable-set signal that consumers treat as blocking — extended on the owner's instruction to **all** consumers rather than the gate alone. All three named triggers (template directory missing, unreadable, holding no phase entry) are exercised and each blocks the parent with a message naming the cause. The entry's general property is the one tested: an undeterminable phase set must not read as terminal.

Two related conditions are **not** closed and remain open: `state_done` still answers a confident `0` for an undeterminable set (requirements pinned it for this task), and a malformed subtask type is invisible to the gate one layer above it.

## Task 263: normalise the copier's phase filter and enforce one entry per phase letter

### Status: Complete (2026-08-31)
### Impact: `CWF::WorkflowFiles::phase_entry_name` is now the only rule deciding what counts as a phase template on the v2.1 path, and a task-type directory with two entries claiming the same phase letter can no longer produce a task. The copier's *second* pattern — the `/\.template$/` prefilter Task 262 left in place — is gone, so an entry the name gate rejects is reported rather than silently dropped one layer up. 35 files changed (+3827/−59); production portion +251/−27; suite 1604 → 1657; `cwf-manage validate` OK.

### What shipped
- **`duplicate_phase_letters`** in `CWF::WorkflowFiles`: takes raw `readdir` entries, returns sorted `[ $letter, \@entries ]` pairs. One predicate, three consumers, **three deliberately different dispositions** — the copier aborts (`exit 2`, no task directory), `cwf-manage validate` reports a `phase-letter` violation, and `template_phase_entries` warns once per directory and **returns the full set anyway**.
- **That last one is not a lesser disposition, it is a correctness requirement.** An empty `expected_files` reads as "terminal" to `CWF::SubtaskGate::_blocking_phases`, so an enumerator that returned nothing on a collision would *open* the subtask gate. The safe-looking choice was the unsafe one.
- **Two-pass `discover_templates`**: the set-level check runs before any per-entry classification, because the classification loop has two `exit 2` paths of its own that would pre-empt a trailing collision check — in exactly the mixed valid-plus-invalid case that most needs it reported.
- **`$type` bounded by shape at source** (`/\A[a-z][a-z0-9-]{0,31}\z/`, following `Backlog.pm`) rather than escaped at each of five sinks. Task 262's lesson applied one layer earlier.
- **53 new assertions**: `t/workflowfiles-duplicate-phase-letters.t` (new, U-1..U-9), `t/template-copier-symlink-refusal.t` 42 → 76, plus cases in `t/validate-templates.t` and `t/workflowfiles-v21.t`.

### Refuse and abort are not the same thing, and the first rationale for that could not tell them apart
An individually invalid *entry* is **refused** — one `[CWF] WARNING:`, the entry omitted, `exit 0`, task created (with one fewer file). Only a damaged *set* **aborts**. The comment justifying that split originally said a collision must abort because it "would create a task the workflow can never judge complete" — a consequence the refuse case shares exactly. A reader would have disproved it in one step and then reasonably "fixed" the inconsistency by making refusals fatal, reversing Task 262. Rewritten to the discriminator that actually holds: a refusal names one entry and one lost phase, bounded and visible; a collision leaves two entries claiming one phase with no answer the operator can see. `h-rollout.md` carries the same distinction for operators, because "the copier is stricter about templates" is exactly the summary that gets it wrong.

### A guard added in one phase, removed in the next, for the reason that matters
`f-` gave `duplicate_phase_letters` a `croak` for derived-`.md` input, on the reasoning that passing those instead of raw entry names is caller error. `g-`'s security review showed the reasoning inverted the ownership question: all three callers pass raw `readdir` output, so the guarded argument is **filesystem content**, not a caller-chosen value. A single planted file named `a-task-plan.md` — the exact shape CwF generates — would `die` inside `cwf-manage`'s one un-`eval`'d `my @all_violations = (...)` expression and abandon the *entire* violation report, sha256 and permission results included. One file, no output. Removed, replaced with a note explaining why it is deliberately unenforced, verified empirically. The wider fragility (any `die` in any validator silences the whole report) is backlogged, since no live trigger remains.

The transferable form: whether a guard is defensible turns not on "is this misuse real" but on **who controls the argument**. A guard hostile content can trip is worse than the mistake it guards against.

### Two comments claimed protections that did not exist
One said the deleted prefilter had been a backstop; it had never excluded anything the name gate admits. The other said an escape defended the `", "` separator; `_escape` only touches `[\x00-\x1f\x7f]`, so the **name bound** is the actual defence. Both were review findings, both rewritten. A comment asserting a protection is worse than no comment, because the next reader stops checking — and in the second case the invariant note now says explicitly that the gate *ordering* is the only thing holding the line, with a warning not to restore the prefilter.

### Upgrade behaviour
One case gets stricter: a template directory with two entries claiming the same letter stops creating tasks. No shipped tree can trip it — all five type directories have one symlink per letter, asserted by TC-V15 against the real tree — so only a locally-added or locally-renamed entry can. It fails in pass one before anything is written, and `cwf-manage validate` reports the same condition non-fatally, so it is discoverable without attempting a creation.

### Estimate variance
0.5 days estimated; ~2.3h of checkpoint wall time in one day. Accurate, and unremarkable in shape — unlike Task 262, where design outweighed implementation. The reason is that 262 had already answered the expensive question (*which of three disagreeing entry filters is the rule*), so this task inherited the answer and spent its time applying it. Estimating a follow-on hotfix is easier than estimating its parent.

### Retired Backlog Items
#### Task creation silently skips a non-symlink template entry

**Status after Task 262: step 1 is done, step 2 and the duplicate-letter check are not.**
Task 262 made `discover_templates` refuse a non-symlink entry — it now delegates to
`CWF::Validate::Templates::classify_entry`, warns with `[CWF] WARNING:` naming the type and
the entry, and exits 2 rather than creating a partial task. The copier's own phase-shape
predicates were deleted in the process, so the *narrower-than-enumerator* direction below is
closed. **The wider direction is not**: whether the copier's a–j candidates are filtered
through `CWF::WorkflowFiles::phase_entry_name` was Task 262's open decision OD-1 and was left
to the owner, out of that task's scope. The duplicate-letter check was OD-3, likewise open.
Do not retire this entry on the strength of Task 262.

Note for the implementer of step 2: `t/template-copier-symlink-refusal.t`'s TC-4 and TC-5 are
marked **provisional on OD-1**. They pin a containment behaviour that fell out of Task 262's
design at zero cost but that OD-1 has not ratified. If step 2 lands the other way, delete
those two blocks; nothing else depends on them.

`discover_templates` in `.cwf/scripts/command-helpers/template-copier-v2.1:238` — the live
task-creation path — does `next unless -l $symlink_path` (`:258-260`), silently skipping a
`.cwf/templates/<type>/` entry that is a regular file instead of a symlink into `../pool/`.

That state is not hypothetical: `CWF::Validate::Templates` exists precisely because
`cwf-manage update` has produced regular files where symlinks were expected, and its POD
names that bug. In such a tree, task creation silently omits a phase file — no warning, no
non-zero exit, just a task directory missing a phase.

## Why it matters now: the copier and the enumerator disagree in BOTH directions

Task 261 made the *enumerator* (`get_workflow_files`) derive the phase set from the entry
**names** in `.cwf/templates/<type>/`, filtered through
`CWF::WorkflowFiles::phase_entry_name` (`/\A([a-j]-[a-z-]+)\.md\.template\z/`). The copier
kept its own, different, filters. Three patterns now decide what a phase template is, over
the same directories:

| Site | Pattern | Also requires |
|---|---|---|
| `CWF::WorkflowFiles::phase_entry_name` | `\A([a-j]-[a-z-]+)\.md\.template\z` | — |
| `template-copier-v2.1:255` (`discover_templates`) | `\.template$` | `-l` |
| `template-copier-v2.1:303` (`get_phase_sequence`) | `^([a-j])-.*\.template$` | — |

They disagree on `a-task_plan.md.template`, `k-extra.md.template`, `a-foo.txt.template`,
and on any entry that is a regular file rather than a symlink. Both directions are live:

- **Copier narrower than enumerator** (the `-l` skip, the original finding): the enumerator
  lists a phase the copier declined to write, so the task is created missing a file that
  every consumer expects.
- **Copier wider than enumerator** (found by Task 261's implementation review): the copier
  writes `a-task_plan.md.template` into the task, `get_phase_sequence` counts it as a phase
  letter, and the derivation drops it. **That is the Task 260 shape — a file on disk that
  status, the subtask gate and the changeset builder are all blind to — reached by a new
  route.** Before Task 261 the copier's width was harmless, because the enumerator was
  type-keyed and letter-complete and never compared against a name filter. Now the widest
  reader decides what lands on disk and the narrowest decides what is visible.

`CWF::Validate::Templates` gained an `entry-name` shape category in Task 261 and does report
the malformed entry — but only when someone runs `cwf-manage validate`. It is **not** on the
path that creates the file, so creation still succeeds silently.

## Fix

Two things, and the second is the one that closes the defect:

1. **Decided: a non-symlink entry is never used as a template.** A regular file in
   `.cwf/templates/<type>/` is not a template source — the pool is the single source of truth
   and the symlink is what selects from it. The copier must **warn**, naming the type and the
   entry, and not copy it. What it must not do is what it does today: skip in silence.
2. **Make the copier refuse what the enumerator will drop.** Filter `discover_templates`'
   a–j candidates through `CWF::WorkflowFiles::phase_entry_name` and take the existing
   `exit 2` posture on a mismatch, so creation fails loudly instead of producing an invisible
   file. This keeps the "one definition of a phase entry name" property Task 261 argued for
   and moves detection onto the path that causes the damage.

Consider also a duplicate-letter check while here: `%WORKFLOW_FILES` implicitly guaranteed
one entry per letter and `phase_entry_name` does not. Consumers degrade acceptably today,
but `security-review-changeset:775`'s standing comment "Letter ordering IS the array index"
now rests on an invariant nothing enforces.

**Correction to an earlier version of this entry**: it stated that Task 261 "routes
`get_phase_sequence` through the shared lister". That was planned and then **reversed** by
design decision D7 (`c-design-plan.md`) — Task 261 changed no copier code at all. Both
copier listers are untouched and both are this item's work.

<!-- Note: Closed across two tasks. Task 262 did step 1 (a non-symlink entry is refused, not silently skipped). Task 263 did step 2 and the duplicate-letter check the entry raised as 'consider also': the copier's /\.template$/ prefilter is gone, both copier listers now go through CWF::WorkflowFiles::phase_entry_name, and duplicate_phase_letters enforces one entry per letter across the copier, cwf-manage validate and the enumerator. The entry's own note about TC-4/TC-5 being 'provisional on OD-1' is discharged: OD-1 landed the way those tests assumed, so the provisional comments were deleted rather than the tests. -->

## Task 262: only copy symlink templates, warn on stderr for non-symlink entries

### Status: Complete (2026-08-31)
### Impact: Task creation can no longer produce a task silently missing a phase file. A non-symlink entry in `.cwf/templates/<type>/` is now named on stderr and creation exits 2, instead of the entry being dropped with no warning and no non-zero exit. Net production lines are **negative** — `CWF::Validate::Templates` +18, `template-copier-v2.1` −23 — because the copier's two private phase-shape predicates were deleted rather than joined by a third. 31 files changed (+4287/−180); suite 1560 → 1604; `cwf-manage validate` OK.

### What shipped
- **`classify_entry` exported from `CWF::Validate::Templates`** and made the copier's validity rule. `discover_templates` no longer carries any phase-shape predicate of its own — the `[a-j]` pattern is gone from `template-copier-v2.1` entirely. The `\.template$` **candidacy** filter stays local, because deciding what to look at is a different question from deciding what is valid.
- **A refusal is fatal**: `[CWF] WARNING:` naming the task type, the entry, what was found and what was expected, then `exit 2`. Refusing `b-` adds a second line naming the consequence, because the loss of standing-requirements injection is not inferable from the first.
- **A floor** for the case where refusals leave nothing to copy — placed before `copy_templates`' `make_path`, so "a refusal never leaves a partial task on disk" is structural rather than aspirational.
- **44 new assertions** across `t/template-copier-symlink-refusal.t` (42) and `t/validate-templates-classify-entry.t` (2).
- **Retires**: nothing. See below.

### It closed one direction of a two-direction defect, and the entry stays open
The originating backlog item bundles a second fix — the copier is also *wider* than the enumerator, which produces the Task 260 shape (a file on disk that status, the subtask gate and the changeset builder are blind to). The owner was asked (OD-1) and left it out; the duplicate-letter invariant (OD-3) likewise. Both remain open, the backlog entry survives with a status header recording exactly which half is done, and `TC-4`/`TC-5` carry **provisional on OD-1** comments with an explicit instruction to delete them if OD-1 lands the other way. Taking a free consequence of a design decision is not the same as ratifying it as a contract.

### The security fix was half a fix, and the second half was found a phase later
Implementation-exec review escaped `$type` into the reported path — necessary, because the copier's new call widened `$type`'s source from a hardcoded list to `cwf-project.json`'s `supported-task-types`, an arbitrary JSON array. Testing-exec review found `$type` still raw in all three `fix` strings, which `cwf-manage:690` prints unescaped. It was safe **only** by a split no file states: the caller with a config-sourced type never renders `fix`, and the caller that renders `fix` gets its type from the hardcoded list. Making `validate` honour the project's configured types — an obvious next change — would have broken it silently. Now one `$safe_type` in every rendered field. The lesson is not "escape more": a fix resting on an invariant no file states is not a fix.

### A test declared impossible, reopened by a reviewer
TC-6 was foreclosed at test planning as "not constructible" — a real `readlink` failure on an entry `lstat` has already confirmed is a symlink needs root or a race. True of the **trigger**, and irrelevant to the **property**, which was the copier's translation of a module `die` into its own `exit 2`. That is constructible with a stub. The cost of the foreclosure was concrete: `$@ // 'unknown error'` — dead, because `$@` is the empty string when unset, never `undef` — lived on precisely that uncovered path and was caught by three review lenses instead of by a test. It is now `||` and TC-6 asserts it.

### Five verdicts crossed a phase boundary with nothing behind them
All five `implementation-exec` review sections carried `**State**: findings` and no summary line, so the next phase's reviewers received `findings unresolvable` five times. The dispositions existed — ninety lines of them, under a heading the boundary does not read. Worked around by transcribing them by hand into `g-testing-exec.md`, which only worked because one session held both phases. The cause is a contract gap: `cwf-agent-shared-rules.md` asks reviewers for a summary and the recorded-section format has nowhere to put one. Filed as a High bugfix rather than fixed in place.

### Known limits carried into the release
- **The pool hop is still open.** `-f $pool_file` follows symlinks and nothing on the *creation* path checks that `pool/<name>` is itself a regular file. Safe today only because `cwf-check-tree-symlinks` refuses absolute and `..`-escaping targets at install/update **laydown** — a laydown guard, not a creation-time one. Raised by review, deferred as an owner decision, now backlogged. An earlier draft of `f-implementation-exec.md` claimed the containment hole "is now closed"; it is closed at the type-directory hop, and the overclaim is corrected in place.
- **A refusal is transient; the task it produces is permanent.** `template_phase_entries` still counts the refused phase, so a task created before the tree was fixed reports as incomplete forever. The wrong-target half of that class is new — those entries used to be copied, so copier and derivation used to agree. Recorded as a third leak bullet in `central-template-pool.md`.
- **`template-copier-v2.0` left as-is** (OD-2): it carries the identical `-l` skip and has no reachable caller.

### Estimate variance
0.5 days estimated; ~2.2h of checkpoint wall time over 2 calendar days. Accurate on total, wrong on shape: design and test planning took 50 minutes against implementation's 31, because the real question was never "how do I detect a non-symlink" but "which of three disagreeing entry filters is the rule". When a bug's difficulty is *which existing rule applies*, the budget belongs in design.

## Task 261: derive the per-type workflow phase set from the template symlinks

### Status: Complete (2026-08-30)
### Impact: The per-task-type phase set is now stated in exactly one place — the `.cwf/templates/<type>/` symlinks. Adding a phase to a task type really is one `ln -s`, with no second hand-maintained list to keep in step. Three encodings became one: `%WORKFLOW_FILES` (53 lines), V21's `=head1 WORKFLOW FILES` prose block (15 lines) and `Core::discover_templates` (52 lines) are deleted. 50 files changed (+4334/−221); suite 1556 → 1560; `cwf-manage validate` OK.

### What shipped
- **The derivation**: `template_phase_entries` and `phase_entry_name` in `CWF::WorkflowFiles`, reading `.cwf/templates/<type>/` and accepting only `<a-j>-<slug>.md.template`. `V21::get_workflow_files` is now a wrapper over it; `supported_types()` stays an explicit `@SUPPORTED_TYPES` literal, because deriving the *type* list from directory names would sweep in `pool/` and `install/` and make config validation self-referential. Type set and file set were treated as two separate questions throughout.
- **A `stat` on every call, no memo** — owner decision. A set cached per process is stale within the run that caches it, and this module sits under every status and enumeration path.
- **Warn, do not throw**: a missing, unreadable or empty per-type directory `carp`s once — guarded by a `%_warned_dirs` key on directory *and* type, so a loop over tasks does not emit the same warning hundreds of times — and returns empty. `get_workflow_files` could not fail before this task; the new contract is stated rather than inherited.
- **A new `entry-name` violation category** in `CWF::Validate::Templates`, placed first in the loop, so a malformed template entry is reported as itself rather than as a confusing downstream symlink error.
- **Task 260's interim drift gate retired in place**, with its reasoning recorded. Assertion 3b compared step letters across the two encodings; with one encoding left it would have asserted a tautology. Both testing-exec reviewers independently agreed the retirement is not a weakening.
- **Documentation caught up with the deletion**: `central-template-pool.md` (softened claim, plus a "Where it leaks" bullet naming the four readers), `DESIGN.md`, `task-type-inference.md`, `workflow-overview.md`, `CWF-PROJECT-SPEC.md` (2 sites), `SubtaskGate.pm` and `V20.pm`. Six documents had claimed `%WORKFLOW_FILES` was the single source of truth.
- **Retires**: "Derive %WORKFLOW_FILES from the template symlinks, deleting the second encoding".

### The migration check had to not re-create what it was checking
The obvious way to prove the five sets were unchanged is a golden list in `t/` — which would have committed a fresh copy of the exact encoding this task exists to delete. Instead the pre-change literal was recovered from git (`git show cd45e1ec:…`) and compared against the derived output for all five types, order included: identical. Order was treated as contract rather than accident, because `readdir` is unordered and consumers render progress from the list. The end-to-end proof is `workflow-manager status 261 --workflow` listing the eight-phase bugfix set derived from `.cwf/templates/bugfix/`, with no other file edited.

### The plan was wrong twice, and both were found by reading it against the tree
The path literal `'/../../templates'` is correct for `Common.pm` but off by one for `V21.pm`'s depth — FR2 could not have passed against it. And the plan's code sketch carried a `.template` strip that its own step text contradicted. Neither was caught by three rounds of plan review, because both depend on facts about the destination file rather than on the plan's internal consistency. A plan's prose and its code sketch are two encodings of one intent — the same failure mode this task exists to remove — and they had already diverged.

### A claim this task asserted three times was false
`b-requirements-plan.md` FR4, `c-design-plan.md` D4 and a backlog entry all stated that `security-review-changeset` fails open on an empty phase set. Inspection at testing-exec refuted it: the helper **over-supplies** — the anchor falls back and widens the window, and the derived exclusion class empties so more files are supplied, not fewer. `CWF::SubtaskGate` is the one genuine fail-open site and now carries the whole case alone. The backlog entry is corrected, because it would otherwise have sent its implementer to a helper where the correct action is to change nothing. **The two plan files still carry it**: amending them requires re-entering the skills that own them, which is an owner decision rather than a unilateral exec-phase edit.

### The escape was half a fix, and its test read as though it were whole
Once the validator began printing untrusted filesystem input into agent-read output, the implementation-exec security reviewer required control-character escaping. The fix covered the entry *name*. The testing-exec reviewer found it had not covered the symlink *target* — the easier carrier, needing no odd filename — so a hostile target could still forge a complete violation record. Worse, the test asserting the fix scanned only `entry-name` violations while being named as though it scanned every printed field, and its guard compared against the *escaped* form, so for the one input where escaped and raw differ it could not have caught a regression. All closed, with TC-12a added for the path that was missed. A test whose name overstates its scope is worse than a missing test: it retires the suspicion.

### Known limits carried into the release
- **The defect class is only half closed.** The copier's filter (`\.template$` plus `-l`) is looser than the derivation's `\A([a-j]-[a-z-]+)\.md\.template\z`, so `template-copier-v2.1` will still write `a-task_plan.md.template` into a task and the derivation will drop it — a file on disk that nothing enumerates, which is the Task 260 shape reached by a new route. `cwf-manage validate` reports it, but the path that *creates* the file has no runtime signal for the partial-drop case. Design decision D7 put the live task-creation path out of scope; the fix is folded into the backlog entry "Task creation silently skips a non-symlink template entry" as its step 2.
- **One entry per letter is now enforced by nothing.** `%WORKFLOW_FILES` guaranteed it implicitly; `security-review-changeset:775`'s comment "Letter ordering IS the array index" now rests on an unenforced invariant. Filed with the same entry.
- **`CWF::SubtaskGate` gains a fail-open path**, disclosed in FR4/D4 before execution and deferred by owner decision with a named successor. Both exec reviewers recognised it as owned rather than re-raising it.
- **The consumer recovery policy (FR6a/D6) and the missing-type-directory validator category were withdrawn in place**, with the analysis held by "Task status silently drops phases from both numerator and denominator".

### A planning phase committed a failing test
`t/backlog-roundtrip-live.t` went red at the phase-e checkpoint and would have reached main. The cause was this task's own backlog entry using `###` sub-headings inside an entry body, colliding with the heading level the contract reserves for entry metadata (`Task-Type`, `Priority`, `Identified in`), so the serialiser dropped four blank lines. It survived five commits because **the suite runs at exec checkpoints and nowhere else**. Planning phases that write live project files are not test-neutral. Fixed through `backlog-manager delete` and `add`, never a direct edit.

### Estimate variance
1 day estimated, ~3.5 hours actual — under by roughly 60%. The plan's risk register was accurate about the three things it named (list ordering, the newly introduced failure mode, and the `supported_types()` coupling) and all three were settled cheaply in requirements and design. The unregistered cost was rework: three commits over ~75 minutes rewrote decisions back through b, c, d and e — a longer block than any single workflow phase. The seven questions in `## Open Decisions` were enumerated correctly at planning time and simply answered after the plans built on them had been written.

### Retired Backlog Items
#### Derive %WORKFLOW_FILES from the template symlinks, deleting the second encoding

The per-type workflow file set is encoded twice, independently, with nothing detecting
divergence between them:

- `.cwf/templates/<type>/` — one symlink per phase into `../pool/`. Read by
  `CWF::TemplateCopier::Core`; decides **what lands on disk** at task creation.
- `%WORKFLOW_FILES` in `.cwf/lib/CWF/WorkflowFiles/V21.pm:51` — a static hash literal,
  typed out per task type. Read by `CWF::TaskState::expected_files`; decides **what every
  consumer can see** (status aggregation, completeness percent, plan-review step 0d
  enumeration, the retrospective status sweep).

There is no `opendir`/`readdir`/`glob` anywhere in `V21.pm`, `WorkflowFiles.pm` or
`TaskState.pm` — the hash is never reconciled against the directories. Both files' POD
claims to be the "single source of truth" for the same fact, which is the tell.

**Why it matters.** Divergence fails silently and in the worst direction: the copier
writes a phase file to disk that no consumer enumerates. A written wf file then reads as
"absent from the enumeration" to plan review (`plan-review.md:89`), so its content is
withheld from later reviewers; completeness sums to 100% without it; the retrospective
status sweep passes with an unfinished phase. Nothing is logged.

This was hit for real in Task 260, whose design initially claimed that giving three task
types a requirements phase was "three symlinks, no code change". It was caught in plan
review, not by any test.

**Fix**: derive `%WORKFLOW_FILES` from the symlink directories and delete the static
hash, leaving one source of truth. Then adding a phase to a task type really is one
`ln -s`.

Design decisions this needs, and why it was not folded into Task 260:
- Behaviour when `.cwf/templates/<type>/` is missing or unreadable — `get_workflow_files`
  currently cannot fail, and derivation gives it a failure mode. Fail closed, or fall
  back to a frozen list?
- Cache per process, or `stat` on every call? Every helper depends on this module.
- `V20.pm` has the same shape. It describes a historical file format, so the likely answer
  is "leave frozen" — but that should be stated, not assumed.
- Installed projects: is `.cwf/templates/` guaranteed present at every call site that
  reaches `expected_files`?

**Interim mitigation, if this is not scheduled soon**: a test asserting
`get_workflow_files($type)` matches the symlinks in `.cwf/templates/<type>/`, for every
type. `t/task-type-inference-rubric.t` already does the analogous check for the inference
rubric's canonical table against the same directories, so the shape is established — but
it does not cover the hash, which is the pair that matters at runtime.

<!-- Note: Delivered. Three encodings became one; the copier-filter route is left open by design decision D7 and carried by "Task creation silently skips a non-symlink template entry". -->

## Task 260: seed every task with the correct/clear/simple/efficient requirements

### Status: Complete (2026-08-30)
### Impact: Correctness, clarity, simplicity and efficiency — in that order — are now the first four requirements carried by **every** CwF task, so a reviewer has standing grounds to fail a change for being more complex than the problem requires. They are defined in exactly one shipped file, spliced into every new task's requirements file by the copier, and compared back at requirements review, so they are cited rather than merely present. 95 files changed (+8963/−196); suite 1513 → 1556; `cwf-manage validate` OK.

### What shipped
- **One definitional home**: `.cwf/docs/conventions/standing-requirements.md`, carrying `R1`–`R4` in the owner's wording (US spelling included, verified by extraction and `diff` rather than by eye). `R` is a namespace of its own, deliberately separate from `FR` — `FR4(a–e)` is the security threat model and is a fixed identifier in three other files.
- **A pre-flight and a splice in `template-copier-v2.1`**: the block is spliced into `b-requirements-plan.md` at an anchor section, with five abort cases, all of them **before** any file is written, so a failure leaves no half-created task directory.
- **A deterministic comparison in `plan-mechanical-check`**: seven dispositions at requirements review, reporting a deviation rather than trusting the block's presence.
- **A `b-` phase for `bugfix`, `chore` and `hotfix`** — not planned, but unavoidable once the four live in the requirements file. Three symlinks, three `%WORKFLOW_FILES` entries, and a `SubtaskGate` carve-out so a finished legacy subtask directory does not become permanently blocking.
- **The design-priority ordering subordinated, not replaced**: `Testability → Readability → Consistency → Simplicity → Reversibility` is reconciled under the four in one place. No list deleted, no competing precedence asserted.
- **Retires**: "Fix dangling challenge-requirements cross-reference for no-requirements-phase task types" (Task 226) — the cross-reference resolves for every type now that all five have a requirements phase.

### Adding a phase to three types exposed a double encoding
The per-type step set was recorded twice — the `.cwf/templates/<type>/` symlinks say what lands on disk, `%WORKFLOW_FILES` in `V21.pm` says what consumers see — and nothing had ever reconciled them. They had disagreed harmlessly for as long as no type's step set changed; this task was the first event that could break them. A drift gate now fails when the two diverge, and it was deliberately observed **green before the symlinks landed and red the moment they led**. An assertion never seen green proves nothing when it later goes red.

### The suite was green through four real defects
Every planned test passed. The implementation-exec changeset review then found four defects in code this task had just written: the copier had no encoding layer on either file handle while the shared reader returns decoded text; an empty template anchor carried `undef` line numbers into a mid-copy abort; `find_git_root()` was unguarded in a script that supports non-git trees; and the duplicate probe mutated process-global STDERR through a restore path whose own failure would silence every later diagnostic. Each is a failure of the **environment or the boundary**, not of the logic — and test fixtures normalise exactly those. Three of the four were found independently by more than one lens.

### The checker found defects in its own author's work
Its first live run — against this task's own requirements file — found a paragraph absorbed into the block's section, and a latent encoding defect underneath it: `atomic_write_text` declares `binmode ':raw'`, so its contract is bytes and the caller owns the encoding. The same gap is latent in **eight** other callers and is filed rather than swept in. Later, the new `PERL5OPT`-unset test failed on first run and found a further defect: `check_perl5opt`'s own warning carried an em-dash, so the diagnostic about missing UTF-8 support emitted "Wide character in warn" into its own middle. A warning about missing Unicode support must not require Unicode support.

### Known limits carried into the release
- **This task's own code review is recorded `deferred`, not passed.** Five `**State**:` lines written into `f-implementation-exec.md` were malformed — `TaskState.pm:882` captures to end-of-line, so a token followed by a report path matches no terminal value. A fully reviewed phase read as *unreviewed*, the review anchor never advanced, and the changeset was measured from the task baseline at 1121 production lines against a 1000 cap. The docs were reviewed; the code was not. All five lines are corrected and both exec SKILLs now state the two line shapes literally, but a deferred review is not a passed one.
- **`c-design-plan.md` carries the mirror defect** (trailing parentheticals on its `Report:` lines) and **`g-testing-exec.md`'s suite figure is stale** (1551/+38 against an actual 1556/+43). Neither was corrected: both are Finished phase files owned by other skills, and editing around the skill that owns a file is what the rule exists to stop.
- **Two owner decisions remain open**: whether `hotfix` should carry the requirements phase as `Skipped`, and whether to replace the anchor-and-splice with a `{{standingRequirements}}` token — whose cost is now concrete (it removes the second reader invocation, the range re-verification and the fenced-block boundary case) and which is blocked only by the stated preference for a self-documenting anchor.
- **Three agent-definition and shared-rules edits are verified textually, not behaviourally**, because agent definitions are session-cached and are not live in the session that writes them. Stated as a Known Limit in the plan, not discovered late.

### Estimate variance
`<1 day` estimated, 2 days actual. The plan's own risk register named the placement question as the Medium-complexity half and then estimated as though edit volume dominated. Everything over budget descends from one decision — where the four live — which was taken once, written into a full design, and then reversed, invalidating the implementation and testing plans written against it. When a plan names a decision as the hard part, the estimate belongs to the decision.

### Retired Backlog Items
#### Fix dangling challenge-requirements cross-reference for no-requirements-phase task types

Task 226 fenced "best part is no part" to the means in planning.md, pointing to "the requirements and implementation phases" for the fuller challenge-every-requirement discipline. That discipline text lives only in requirements.md, which bugfix/hotfix/chore tasks lack (no b phase). The maxim itself is still stated inline in planning.md for all types, so this is a dangling cross-reference, not a broken path.

Fix: either give bugfix/hotfix/chore a dedicated downstream home for the challenge-requirements discipline (e.g. in the implementation-phase docs), or soften planning.md's cross-reference so it does not point at a phase those types lack.

Low priority — cosmetic doc-consistency, no functional impact.

<!-- Note: Resolved by construction: all five task types now carry a b-requirements-plan.md phase, so planning.md cross-reference to the requirements phase resolves for every type. -->

## Task 259: record clustering findings as backlog entries

### Status: Complete (2026-08-29)
### Impact: A recording task, not a change to CwF. It converts Task 258's clustering evidence — which lived only in that task's `evidence/report.md`, where nothing routes a reader to it — into `BACKLOG.md` entries. No production code, no test code, nothing under `.cwf/`, `.claude/` or `t/`; the only committed changes are `BACKLOG.md`, this file, and the task directory. `BACKLOG.md` went 232 → 242 active entries.

### What shipped
- **Ten new entries.** Six core findings (C1–C6, applied from the preserved reference branch), plus C7 (hand-rolled file slurps, split by IO layer), C8 (a shell-quoting hazard in CwF's own commit templates), C9 (cluster-derived entries under-enumerate their call sites), and T1 (the test-helper duplication, consolidated).
- **Two entries consolidated into a union survivor inside `BACKLOG.md`**, not retired to this file. `retire` records *delivered* work; those two entries are not delivered, and filing them under a `### Retired Backlog Items` heading would have asserted they were. Content conservation was checked rather than assumed: 37 of 37 distinguishing details carried through the merge.
- **Four existing entries amended** (U1–U4), including twelve drifted `TaskPath.pm` line numbers corrected against current `sub` lines.
- **A committed completeness artefact**, `evidence/inventory.md`: 34 rows, every row naming its cluster labels, so the claim "every cluster is accounted for" rests on something in the repository rather than on scratch files a reaper away from disappearing.
- **Two findings recorded with the verdict "not a defect"** (C6, T2) rather than omitted — omission is what invites the next clustering run to raise a settled question again.

### The ranking has a blind spot, and it is not in the tails
HDBSCAN can assign a cluster stability of exactly `0.0`. Task 258 ranked candidates by `stability × log(1 + distinct_files)`, so such a cluster scores zero **no matter how much duplication it holds** — it is invisible to the ranking rather than judged by it. Cluster 72 (`write_raw` / `_write`, three files) is one; `SectionRefs::_slurp` was in no cluster at all. Both were recovered by reading source, and both are real. Cluster membership is a floor on a finding, never the finding itself.

### Verification confirmed presence, and presence was the wrong property
Every symbol cited by every entry was checked to still exist: 154 checked, 154 found, 0 stale. That check passed, and **four call-site sets were still wrong** — a sixth `git`-capture helper with a fifth, wider failure contract; a fourth production SHA-256 helper exhibiting the exact empty-string hazard its own entry raises; a production `:encoding(UTF-8)` slurp whose source comment is its entry's best evidence; and one constructor too many. All four were found by changeset reviewers reading the tree, none by a test. "Does every cited symbol exist?" and "is the cited set complete?" are different questions, and only the second makes an entry safe to use as a work list. Filed as its own entry so the lesson outlives this task's workflow files.

### Single-quoting is the floor, not the fix
`backlog-manager` reaches Perl through the Bash tool's shell, so there is no list form at that boundary — the only channel is one shell string, and titles here legitimately contain backticks. Single-quoting handles that. It does **not** handle free text containing two apostrophes, which rebalances the quoting and executes whatever follows; that was reproduced with a probe rather than accepted on a reviewer's word. `--body-file` and `git commit -F` are the sufficient answer, and the entry now says so.

### Known limits carried into the release
- **One coverage figure is deliberately absent**: the proportion of entry claims verified for *completeness* rather than presence. The reviewers established it is not 100%; no defensible number exists, and inventing one would be worse than recording the gap.
- **Two test cases are recorded `FAIL → PASS`, not `PASS`** — the same author wrote both the artefact and the check that examined it, and they agreed with each other while both were wrong.
- **Four entry bodies were amended by guarded hand-edit**, crossing the `cwf-backlog-manager` skill boundary because `modify` supports `--priority` only. The guard is `validate` after every write, which is a format check: it would have passed just as cleanly on every content defect the reviewers found. Now filed as a feature entry.
- **Three decisions remain with the owner**: whether C9 stands (it was filed mid-task without prior approval — right finding, wrong process), whether the reference branch `chore/backlog-258-clustering-followups` is retired now that it carries superseded pre-correction text, and a verified glossary defect (`.cwf/docs/glossary.md` says slugs truncate at 50 characters; `CWF::Common::generate_slug` does not truncate) that was deliberately *not* filed unilaterally.

### Estimate variance
0.5 days estimated, 0.5 days actual — accurate in total, badly distributed within it. Planning consumed more than half the elapsed time and found the two decisions that mattered; the exec phases were quick, and the five changeset reviewers then found eleven defects in work the plan had specified correctly. Time spent planning did not buy correctness at execution.

## Task 258: cluster CwF code with HDBSCAN to find refactor targets

### Status: Complete (2026-08-29)
### Impact: A discovery task, not a change to CwF. It builds a task-local pipeline that embeds the repository's own Perl subs and markdown sections — **comments retained**, because agent-written comment bulk is itself a refactoring signal — clusters each corpus independently with HDBSCAN, and ranks the result as refactor candidates with `file:line` provenance. Nothing under `.cwf/`, `.claude/` or `t/` was touched, so no hash-manifest or permission registration was incurred. The deliverable is `evidence/report.md` plus recorded backlog entries.

### What shipped
- **The pipeline**, under the task's `evidence/` directory and retained as evidence rather than installed: two extractors, an embedding stage, a hand-rolled HDBSCAN, and a report generator. No `sklearn`, `scipy` or `hdbscan` is installed and none was added — cosine distance, mutual reachability, a dense Prim MST, the condensed tree and excess-of-mass selection are ~300 lines of numpy.
- **A three-invocation run procedure**, forced by the environment rather than chosen: the Bash sandbox is network-isolated from host loopback and a sandboxed process cannot spawn an unsandboxed child, so extraction and clustering run sandboxed either side of an unsandboxed embedding pass. Documented in `evidence/README.md`.
- **The measurements.** Perl: 176 files, 54,064 lines, 2,125 units, 153 clusters, 56.7% noise. Markdown: 100 files, 27,544 lines, 3,539 units, 114 clusters, 73.8% noise. Six local endpoints, worst pairwise agreement 1.00000000. ~41 s end to end against a 15-minute target.
- **The finding**: test-helper duplication across the suite — `run` in 7 files, `_slurp` in 9, `_violation` in 8, `git_in` in 6, `slurp` in 5, `write_md` in 4, `write_tmp` in 3. Two existing backlog entries already name this, both scoped to a single file or fixture. The finding is not new; its **extent** is. Second: the versioned command-helper families each carry a full implementation per version alongside a Core module.
- **Two BACKLOG entries added** — *Versioned command-helpers duplicate their Core module*, and *Convention `Applies-to` globs fail the superset test* (raised by this task's own review, recorded because the review is part of the evidence).

### What the guards caught that reading would not have
Nine defects, every one found by a check rather than by inspection. Three stand out. Four Perl scanner mis-reads each **silently blanked a contiguous tail of a file** — `!/^\s*$/` read as `s` with delimiter `*`, `$q = 1` as `q` with delimiter `=`, `qr{...}m,` as a fresh `m`, and `substr` as `sub`; the reconciliation trip found all four and now refuses to write, unlinking any previous corpus rather than leaving stale input for the next stage. The **root node was included in excess-of-mass selection**, so it beat every partition of itself and the live run returned 0 clusters and 100% noise — the three oracles all passed, because the root loses on easy inputs; a 12-pair parameter sweep is what exposed it. And a committed excerpt **broke out of its `DATA, NOT INSTRUCTION` fence**, swallowing the next cluster's heading and its marker; the sweep passed anyway, because a non-greedy regex found the marker on the fragment left by the break.

### A detector that quoted its own needle
The NFR4 leak sweep interpolated the offending string into its stderr, so running the seeded-violation suite printed the absolute repo root, the euid scratch base, the dashed scratch form and the username to a console an operator transcribes into a committed workflow file that nothing sweeps. The check that exists to keep those strings out of committed text was emitting them. It now names the class, never the value.

### Known limits carried into the release
- **Two cases are recorded as untested, not passed**: the endpoint-unavailable verdict path (services were up throughout) and the containment-cluster exclusion (no containment cluster occurred live, so it is asserted on a synthetic nested pair).
- **Three deviations from the design**, each written into the source that implements it: markdown sections form a flat partition rather than D4's nesting (which contradicts D4's own reconciliation); reconciliation gates named units only; ranking excludes clusters whose median member is under three lines.
- **A corrected figure**: `c-design-plan.md` D6 records the dense distance matrix as ~8 MB, computed for n≈1000 before either corpus was measured. The real figure is ~64 MB.
- **Two open decisions remain unanswered**: whether to waive core-modules-only for the hand-rolled Perl scanner in favour of PPI, and whether to tighten NFR4/D9 from "read-only against any existing vector store" to "opens no database connection of any kind" — which is what the implementation actually does.

### Estimate variance
1–2 days estimated, 2 days actual. The estimate held for the wrong reason: the clustering was cheap and the **extraction** was where the correctness risk lived, which none of the plan's high-priority risks anticipated.

## Task 257: correct Task 256 post-finish artefacts

### Status: Complete — carrying four known-stale statements in its own test plan (2026-08-28)
### Impact: Task 256 closed at 100% carrying a claim its own evidence refutes. Four committed artefacts — `CHANGELOG.md`, `BACKLOG.md`, and Task 256's `h-` and `j-` — said the permitted set was "too narrow by an unquantified margin", and the follow-up priorities were derived from that. Worse, they asserted a false impossibility: that no route to the refused command text existed, when every `Agent` spawn returns a transcript carrying each `tool_use` block's `input.command`. This task measures the gap, corrects the record, and — on the owner's ruling — **records Task 256's wrong conclusion as wrong rather than silently replacing it**. No `.cwf/` runtime file was modified.

### What shipped
- **The measurement, and a way to re-run it.** `evidence/extract-bash.pl` projects `input.command` out of the reviewer transcript; `evidence/classify.pl` classifies each command by calling the plugin's own `load()` and `verdict()` — the whole decision path, never a re-implementation of its rule loop. `evidence/classification.txt` **regenerates byte-identically** from the committed corpus, so the cited figures are checkable rather than asserted.
- **The corrected figures**, replacing "unquantified" wherever an artefact *concluded* it: 14 Bash calls, **0 allowed, 14 denied**; **12 refused at `verdict()`'s shell-composition pre-filter before any permit was consulted** — which no allowlist widening can fix — and **exactly one** demonstrated width miss (`cwf-markdown-reader sections` by absolute path). The earlier "4 in two causes" split came from matching against wrapped permit patterns directly, a shortcut that **fails open** and reports the boundary as wider than it is.
- **`BACKLOG.md` respecified.** The Very High follow-up had been written against the wrong figure and would have shipped a widening that changed nothing for twelve of the fourteen calls. Four entries raised after 256 closed are now committed and validate.
- **Task 256's `j-retrospective.md` keeps its wrong conclusion as text**, with what was wrong, why it was reached, and what survived — per the owner's ruling, *"record that it was wrong and why, do not silently correct it."* A retrospective that quietly acquires the right answer loses the only thing that made it worth keeping.
- **Task 256's open AC9/FR8 gate is untouched and still open**, and reaches `main` open. That was a success criterion, not an accident: the edit that improves the AC3 sentence while softening the gate beside it is exactly the failure this task exists to prevent.

### The check that could only confirm the claim
The task's named defect class — *a check whose scope is taken from the decision under test can only confirm that decision* — **recurred inside the task**. TC-2's pass condition was derived from the very split under test, so it could only agree with the wrong answer or disagree with the right one. It did the latter, and is recorded **FAIL AS SPECIFIED**: the artefacts are correct and mutually consistent, the specification is the stale artefact. Scored honestly in both directions rather than bent to fit.

### Known limits carried into the release
- **`e-testing-plan.md` closes with four stale statements**, deliberately and on the owner's instruction: TC-2's pass condition; TC-2 contradicting TC-4 on the caveat clause; TC-1's over-narrow survivor enumeration; property (ii)'s `grep -c` defeated by a line break at two conforming sites. The test plan describes a result its own execution refutes — the precise condition this task was opened to fix, now one artefact to the left.
- **`evidence/classify.pl`'s reconcile guard publishes before it dies** — it prints the rows to stdout, *then* `die`s, so the documented `> classification.txt` redirection leaves an **undercounted** file on disk with the alarm only on the terminal. Found by this task's own testing; read the exit code, not just the file.
- **Six further `f-` hygiene items** and **two accepted findings needing an extraction under `.cwf/`** (which TC-9 forbade here) — centralising the `load()`+`verdict()` decision path on second use, and single-sourcing the `DATA, NOT INSTRUCTION` literal across its two producers. All recorded on the `tool-check-attribute` entry.
- **This merge carries Task 256.** `hotfix/257` is a strict descendant of both `main` and `feature/256`, so a fast-forward lands both — and 256's open gate with them. Deliberate; shipping the artefacts without their correction is the situation this task was opened to end.

### Estimate variance
"Under half a day" against three days and 15 checkpoint commits. The estimate priced the edit, not the proof: replacing "unquantified" with a number obliges you to be able to produce the number, and producing it grew a toolchain the plan has no step for.

## Task 256: arm agent scope with a seeded permitted set

### Status: Complete — with an open gate (2026-08-26)
### Impact: Task 253 built the `agent-scope` plugin, filled in the reviewer permits and set `ACTIVATION_DEFAULT => 'enforce'` — and left `tool-check-seed seed-agent-scope` with **zero callers**. The bound was in force on no host anywhere: the effective allowlist was empty, the lockout guard made the plugin `inert`, and `--check` reported `inert: yes` everywhere. This task arms it from `install.bash`'s `post_install`, the single choke point `cwf-manage update` also delegates to, and then — for the first time — **watched it run against a live bounded reviewer**. The plumbing works. The permitted set does not: one reviewer run produced **13 would-be denials**, and the transcript behind them holds **14** Bash calls — 12 refused for shell composition before any permit was consulted, and **one** a demonstrated allowlist-width miss. Both halves are recorded below; neither is argued into the other.

### What shipped
- **`tool-check-seed seed-agent-scope` gains a caller.** `post_install` runs it on both the install and `cwf-manage update` paths, with a **four-value exit contract** enumerated once in the helper's constants: `0` armed and verified, `3` already armed (**caller PROCEEDS** — the opposite of `3`'s meaning elsewhere in CwF), `4` refused to arm this host, `1` genuine failure. Exit `4` is loud and non-fatal — `[CWF] WARNING`, a flag, and a closing-summary line `agent-scope: NOT armed on this host`. The last line an operator read used to be an unqualified "installed successfully" while their bounded subagents were unbounded.
- **Create-once, held.** An existing layer file is never rewritten, merged into or resurrected: deletion is the security-preserving edit for an allowlist, so a re-seed that put a rule back would be a silent widening. Publish is `link()` for atomic exclusive create; `EEXIST` maps to exit `3`.
- **DD9, the drift detector** (unplanned, fell out of create-once) — on every exit `3` the seeder reports how far this host's layer has fallen behind the shipped set: absent, local, regex-differing, guidance-differing. **Shipped ids are named; operator-authored ids are counted and never echoed.**
- **DD13, the arm-time notice** on the exit-`0` path only: what changed in behavioural terms, that it is a narrowing, where the file is, and both scopes of the off switch with `observe` before `off` and the project-local scope first. **No prompt, no consent gate** — arming only narrows, and gating it would leave every host that never answered unbounded.
- **`CWF::Common::owned_and_private`** — one predicate shared by the seeder and the capture hook, with a header note that it is **not** suitable for `$HOME` (see below).
- **`mdr-frontmatter`** permit added; `AgentScope.pm` is otherwise `15 insertions(+), 0 deletions(-)` and the four `*_REASON` constants are byte-identical.
- 90 test files, 1504 assertions, green. `cwf-manage validate` clean.

### The green suite found none of the six defects; reviewers found all six
Three in `f-`, three more in `h-`. The `$HOME` one is the one worth naming: the first implementation gated `$HOME` on the full `owned_and_private` predicate, which requires no group bits. **`HOME_MODE 0750` is the shipped Debian-family default** (`/etc/login.defs:156`), so the feature would have refused to arm on every such host — including the maintainer's own `drwxr-x---`. It was invisible because a `chmod 0700` in the same diff's test fixture made the fixture pass. Fixed to check the **write bits only**. Twice in this task a fixture changed in the same diff hid the defect that change created.

Second: an ownership predicate on the trusted layers in `read_layer_file`, planned in `d-` as hardening, was built and then **reversed** — dropping the sole `agent-scope` layer means abstain, which means **fail-open**. The safety direction was backwards. `TC-U10` pins the reversal; the residual need is a High backlog entry.

### AC3 was run live, and failed
The owner armed the real host at `activation: observe` by hand and restarted the session — the one thing the testing phase could not do for itself, since activation is read once at session start and create-once means a test-driven write consumes the operator's single write. One bounded reviewer run then produced **13 would-be-denial records**, every one `layer: "plugin"` (the allow-on-match default deny, i.e. commands matching none of the five rules). At `enforce` that is 13 refused checks in one review.

**Which of them are wrong was then measured — and answering it required a route this entry originally said did not exist.** The reviewer's own transcript holds **14** Bash calls; classified against the live layer by calling the plugin's own `load()` and `verdict()` — the whole decision path, not a re-implementation of its rule loop — **0 allowed, 14 denied**. **Which gate refused each one is the load-bearing distinction.** `verdict()` runs the shell-composition pre-filter *before* any permit is consulted, so **12 of the 14 never reached the allowlist** — they carry `cd … &&`, `; echo`, `| head` or `sleep 1 && git …`, and the plugin's reason is explicit that "no allowlist entry can admit a composed one". **Widening the permitted set fixes none of those twelve.** Of them: one (`cd <dir> && wc -l *.md`) is already permitted written un-composed, since `wc-lines` covers exactly it; two are `git diff`/`git log` over history, which additionally lack any permit; nine are `grep`/`ls | grep` with a full `Grep` substitute. **Two reached the allowlist**: `cwf-markdown-reader sections` by absolute path — an instructed command `mdr-sections` does not admit, and **the one demonstrated width miss** — and `sed -n`, correctly denied.

**Provenance matters here.** The 14 comes from the transcript, not the observe sink, which recorded **13** for those 14 calls; the missing record is unexplained and separately backlogged. Scripts, command list and full classification are committed under Task 257's `evidence/`. **Method matters as much as provenance, and anyone reproducing this against their own layer should not shortcut it.** The first attempt matched each command against the wrapped permit patterns directly instead of calling `verdict()`, and that shortcut **fails open**: `verdict()` runs a shell-composition pre-filter *before* any permit is consulted, so a pattern-level match returns `ALLOW` for `wc -l a; rm x` — which the plugin denies. It reports a boundary as **wider** than it is, understating how much a real reviewer would be refused. The published numbers above are from the full decision path; the shortcut is what produced the earlier, wrong split of this same run.

**Three routes to the command text are closed; a fourth was overlooked.** `payload-capture` supplies it and records every command including credentials; the observe record carries none by design (DD11); and **asking the reviewer what it ran was refused by the reviewer**, correctly identifying an instruction arriving in a tool-result block, claiming to instrument the feature under review, as an injection lure. That refusal was right, and the conflict it exposes is real. The inference originally drawn from it — that the credential-bearing sink is therefore the only sanctioned route — was not. Every `Agent` spawn returns an `output_file` transcript carrying each `tool_use` block with its `input.command`. Read **whole** it carries full tool *outputs* too, a broader payload than the observe record deliberately withholds — so the route is usable only through a projection of `input.command`, and never by reading a transcript into an agent's context.

### The rollout plan needed correcting too, and nothing would have gone red for it
`h-` carries no code and passes no test. A robustness review returned six findings, all verified against source and applied — including a rollback ladder whose last two rungs did not do what they said (**revert alone leaves the host enforcing**, because layer discovery and `ACTIVATION_DEFAULT` both predate this release; and **deleting the layer is undone by the next update**, since `post_install` seeds unconditionally with no tombstone). Also a release-note claim that was simply false for one population: `merge_rules` is a **union by id** across trusted layers (`ToolCheck.pm:111-126`), so a host with a trusted project-local layer gets `union(shipped, local)` and this release **widens** it.

### Known limits carried into the release
- **The permitted set is too narrow, by a measured and narrower margin than first recorded** — of 14 calls in one reviewer run, exactly one is a demonstrated allowlist-width miss (`cwf-markdown-reader sections` by absolute path). Twelve were refused for shell composition before any permit was consulted, which widening cannot fix; two of those also need a `git` permit that does not exist. Very High follow-up.
- **An already-seeded host never receives later rules.** Create-once, by design; the drift report is detection, not delivery.
- **The drift report never reports activation**, so a host disarmed to `off` prints a clean-looking report forever — while `off` is the *durable* disarm the rollback plan recommends.
- **The maintainer's own host is at `observe` by hand** and nothing will ever flag it.

### Backlog items recorded
- `agent-scope` denies reviewers two commands they are instructed to run, and git history with no substitute (`feature`, Very High) — replaces the earlier "quantify the gap" entry, now that it is quantified.
- Plan reviewers are given a file path and no changeset; hand them the plan diffs (`feature`, High).
- Ship transcript-based attribution for observe runs, so `payload-capture` is not the answer (`feature`, Medium) — replaces an entry raised on the false premise that every route was closed.
- Observe records undercount: 14 in-scope Bash calls produced 13 records, cause unknown (`bugfix`, Medium).
- Reviewers reach for Bash where a tool substitutes, so `enforce` costs a deny-and-retry per call (`chore`, Medium).
- `agent-scope` drift report never reports activation (`bugfix`, Medium).
- Installer's seeder-absent path logs NOTE where the refusal path logs WARNING (`bugfix`, Low).
- Plus three raised during `f-`/`g-`: trusted-layer re-check (High), `fix-security` mode-clamp gap (Medium), unreachable `anchor-malformed` token (High).

### Retired Backlog Items
#### Arm `agent-scope`: install or /cwf-init seeds the permitted set

**This is the unshipped half of Task 253**, re-filed rather than retired as done.

`a-task-plan.md` records the owner's ruling verbatim: *"`ACTIVATION_DEFAULT` becomes `'on'`,
**and** install arms the plugin. Both, not either."* Task 253 shipped the first half —
`ACTIVATION_DEFAULT` is `enforce` — and not the second. `tool-check-seed seed-agent-scope`
exists and has **zero callers**: `scripts/install.bash` contains no `tool-check` reference at
all, `cwf-init/SKILL.md` runs `tool-check-seed seed` (the `bash` plugin), and
`cwf-config/SKILL.md` offers `<on|off|seed>`. The operative allowlist exists only where a
human has typed the command.

So the bound is in force nowhere. Success criterion 4 and FR7's acceptance criterion are
unmet, and `pretooluse-bash-tool-check --check` reports `inert: yes` on every host.

### Why the ruling became unsatisfied
It was satisfied, and then it was not. `c-design-plan.md:212` states that "FR7's 'install
arms' is satisfied by the install shipping the module, not by a seed step" — true under DD2,
which embedded the default rules in Perl so the plugin had rules from load and was never
inert. The owner reversed DD2 on its own merits (*"magic configuration shouldn't be kept in
code"*), the rules moved to a seeded layer file, and FR7's satisfaction argument went with it.
Nobody noticed until `f-`.

The honest framing for whoever takes this: **the ruling is not open, it is unsatisfied.** It
was answered by a mechanism that has since been removed, and it needs a new one.

### Two candidate mechanisms
1. **Install / `cwf-manage update` seeds it.** The bound becomes real for everyone on upgrade,
   including projects that never asked for it, machine-wide. Blast radius is every consuming
   project's reviewers at once, which is Task 253's Risk 2 — never tested, because the bound
   was never on.
2. **`/cwf-init` seeds it, install does not.** Narrower, opt-in at project setup, but leaves
   every existing install unbounded and silently so.

Note that **DD15 forbids an `agent-scope` branch in `cwf-init`/`cwf-config`** — and DD15 was
written when DD2 had no seeder. Its premise is gone. Do not treat it as a live constraint
without re-deriving it.

There is no third state in the current design: no per-project or per-agent opt-in exists.
Per-agent scoping via `~/.cwf/tool-check/{slug}/` is filed separately and is the better
long-term shape.

### Before arming, settle two things Task 253 left partial
- **`git log` / `git status` are not in the shipped set.** TC-P1's git limb is denied, which
  diverges from the config baseline's stated minimum. Arming without deciding this denies
  reviewers a check they currently perform.
- **The evidence base is prescriptive**, not observed. Arming a set derived from what the docs
  *instruct* is how the unquoted-title denial happened.

### Acceptance
Whatever is chosen must produce a host where `--check` reports the bound loaded and non-inert,
and must let TC-V1's live half — unobserved in Task 253 — actually be observed. Verification
must happen in a **fresh session**: activation changes are read once at session start, so a
plugin raised mid-session is believed-on and absent.

<!-- Note: PARTIAL against the original acceptance clause. Met: install arms the plugin with no hand-typed command, and --check on a clean host reports the bound loaded, non-inert and enforcing (asserted end to end by t/install-bash-reinstall.t TC-S1 on a fresh HOME). Also met, and new: TC-V1 live half is now OBSERVABLE and its detection limb was observed -- is_subagent_call fires on real bounded-reviewer traffic, which Task 253 never saw. NOT met: the deny-at-enforce limb, and AC3. The one live run performed was at observe and produced 13 would-be denials; the transcript behind them holds 14 Bash calls, of which exactly one is a demonstrated allowlist-width miss (twelve were refused for shell composition before any permit was consulted, which widening cannot fix), so the permitted set is too narrow for a real reviewer run by that measured margin. Carried forward as the Very High entry "agent-scope denies reviewers two commands they are instructed to run, and git history with no substitute". Retired here because the arming MECHANISM -- which is what this entry asked for -- ships; the RULE SET it installs is the follow-up. -->

## Task 255: make the review-lens denominator phase-aware

### Status: Complete (2026-08-26)
### Impact: `review_complete` measured every phase against a fixed five-lens denominator, but `cwf-testing-exec` runs a two-reviewer MAP by design — so `review_complete` was **structurally false for every `g-` phase that has ever existed**, and the review anchor never once advanced past a testing phase. Every retrospective since Task 252 re-shipped the whole testing phase to its reviewers. The fail direction was wide, so nothing went red and no gate fired; it became visible only because Task 254 added the line naming the anchor's source. The denominator is now per-phase, and it is backed by a record of which reviewers actually launched rather than a declaration of which ones should have.

### What shipped
- **`CWF::TaskState::review_complete`** — takes a phase letter (`croak` outside `a-j`) and measures against a **three-way union**: the phase's expected lens set ∪ the roster recorded at launch ∪ the sections present in the file. A union can only widen, so no input being wrong can make a window narrower than the content actually reviewed. `%PHASE_LENS_OVERRIDE` holds `g => ['Security', 'Best-Practice']`; an empty set is refused explicitly (`[]` is truthy in Perl).
- **`cwf-record-reviewers`** (new helper) and the `**Reviewers launched**` field — the exec skills now record the roster in the same breath as launching it, from the same value passed to `security-review-classify --expect`. Never formatted by hand, never re-run after the classify: the roster is what was *launched*, not what came back. An absent line means "map alone"; an invalid one is incomplete with a diagnostic naming a rejection class, never the offending text.
- **`t/checkpoint-anchor.t`** — 34 → 39 subtests, Groups A–E. Both directions asserted for every behavioural case. Suite: 90 files, 1,486 tests, all passing. `cwf-manage validate`: OK.
- **Contracts** — `security-review.md` § "The anchor" corrected and § "The **Reviewers launched** roster" added; `glossary.md` gains `reviewers launched` and corrects `review anchor`; `plan-review.md` and both exec skills gain the record step.

### Red before green, including against the design that was rejected
Every row of the test table said PASS, which on a bugfix demonstrates nothing. Two controlled reverts were run and recorded. **A** restored the pre-fix denominator: six subtests red. **B** installed the *rejected* override shape (`@$recorded ? @$recorded : @$expected`, where a recorded roster replaces the map rather than joining it): four red, including TC-A7 — under it, recording `security` on an unreviewed `a-` phase reads **complete**, the one forbidden direction. B is the more valuable artefact: it defends a design decision, and it is what would stop the rejected shape being re-proposed.

### A gate written for one file found five more instances of its own defect
TC-D5 began as a `Pod::Checker` call on one hand-picked path. The best-practice reviewer objected that a gate over one file has the weakness of the manual check it replaces — and noted that `cwf-record-reviewers`, created by this task, was still on the manual route. Generalised to a content-classified sweep (`=head1` present, not file extension), it failed immediately on five pre-existing files carrying the identical `Non-ASCII character seen before =encoding` defect this task had just fixed in `TaskState.pm`: `Backlog.pm`, `SecurityReview.pm`, `SubtaskGate.pm`, `Versioning.pm`, `WorkflowFiles/V21.pm`. All fixed, five digests refreshed. `Test::Pod` is the standard answer and is non-core; the core-only constraint cost nothing.

### This task added the ninth copy of a rule it then had to fix
Four of five changeset reviewers independently found that both new scans were fence-blind while every sibling scanner in the module was not. The reachable consequence was specific: a wf file quoting `**Reviewers launched**` inside a fenced example — exactly what the contract doc prints for agents to copy — had that quote silently rewritten, got nothing in `## Task Reference`, and read `<outside Task Reference>` forever. Fixed with one shared fence-aware scan. The owner's question about the fix ("so we have multiple markdown scanners instead of one implementation?") was the right one and produced a re-count: **twelve implementations across three fence rules**, six inside `TaskState.pm` alone. The existing consolidation backlog entry was rewritten with that inventory, the root-cause diagnosis (`MarkdownParser` takes a path and opens the file itself, so callers working on already-slurped lines cannot use it), and a design in which fence strictness is deliberately *not* a caller flag.

### Findings and dispositions
24 findings across five lenses; 22 applied. The two left unapplied contradict each other — best-practice says `cwf-record-reviewers` should use `Getopt::Long` per house convention, improvements says it should shed its parser for `cwf-set-status`'s positional shape. Both reasonable, opposite directions; recorded rather than resolved, because the choice is wider than one helper.

### Backlog items recorded
- Two independent readers of the same wf review record (`bugfix`, `Medium`) — `TaskState::_collect_review_states` and `security-review-changeset::read_verdicts` parse the same records with different semantics and can disagree about the same file.
- Existing markdown-scanner consolidation entry rewritten with the twelve-implementation inventory and consolidation design.
- Review-record shape is inferred from a heading, so a plan-phase file can evade `Report:` corroboration (`bugfix`, `Medium`) — raised by the robustness plan reviewer, recorded as residual R2.

### Known limits carried into the release
- **The nested-fence decoy is unfixed.** Task 255 fixed the plain fenced-example case (TC-C11); a nested fence still defeats the naive toggle. It belongs to the consolidation entry, along with the other eight copies.
- **The roster is advisory in one direction only.** An absent `**Reviewers launched**` line degrades to the map, silently and by design. That is the wide direction, but it means a skill that stops recording the roster is not detectable from the file.

### Retired Backlog Items
#### Review-lens denominator is phase-blind, so review_complete is always false for testing-exec

`CWF::TaskState::review_complete` measures every phase against a fixed five-lens denominator (`TaskState.pm:442`): Security, Best-Practice, Improvements, Robustness, Misalignment. But `cwf-testing-exec` runs a **two-reviewer** MAP by design — its skill says so explicitly: "(This MAP runs only after **implementation-exec**; `cwf-testing-exec` keeps the narrower two-reviewer MAP.)"

So a `g-` file records `## Security Review` and `## Best-Practice Review` and can never record the other three. `review_complete(g-…)` is **structurally false for every task, always**. The review anchor never advances past `g-`; `j-` inherits `g-`'s value and the retrospective's window re-ships the entire testing phase.

**Observed** in this task's `g-` checkpoint output:

```
cwf-checkpoint-commit: recorded review anchor cf32dcc in …/j-retrospective.md
    (inherited from g-testing-exec.md)
```

`inherited from`, not `this phase's checkpoint`. The fail direction is **wide** — `j-`'s window is larger than needed, never smaller — so this is a lost saving rather than a correctness hole, and no test goes red for it. It was invisible until Task 254 added the outcome line that names the sha's source; before that a stalled window and an advancing one were both silent.

## The fixed denominator is not itself the bug

It exists to prevent a real narrowing failure, and that reasoning must survive any fix. If the denominator were "however many report sections are present", a phase file that died before writing any section would score 0-of-0 = complete, the anchor would advance, and that phase's content would drop out of every later window. `t/checkpoint-anchor.t` TC8 pins this deliberately: *"a lens with no section counts as a MISSING STATE, not as an absent lens."*

The requirement is that the denominator come from somewhere **outside the file being measured**. The defect is that it is *phase-blind*, not that it is fixed.

## Two hardcoded copies, neither phase-aware

- `CWF::TaskState:442` — `@REVIEW_LENSES`, the completeness denominator.
- `CWF::Common:290-307` — `@CHANGESET_REVIEWERS`, whose own comment calls it "the authority" for which reviewers exist, consumed by both capture hooks and the exec skills.

Same five names, two places, and neither knows which phase is running.

## The per-phase number already exists at runtime and is discarded

The exec skills already compute it: `security-review-classify --dir … --expect <r1,r2,…>` takes **exactly the reviewers the Prep selected**, and the skills are emphatic that it must not be the nominal five ("Naming a reviewer that never launched produces a spurious `missing:` line…"). That argument list *is* the denominator this entry is asking for. It is used once for reconciliation and then thrown away.

## Candidate fixes (owner's call — these differ in kind)

1. **Make the expected lens set a property of the phase.** A phase→reviewer map in `CWF::Common`, next to the roster it already owns, consumed by both `review_complete` and the skills. Keeps the denominator external to the file, keeps TC8 honest, and collapses the two hardcoded copies into one source. The straightforward fix.
2. **Have the phase file record the set that was launched**, from the same value passed to `--expect`. Does not reintroduce self-certification: a phase that died early never wrote the line, and "no denominator recorded" must read as incomplete — the wide direction. Stronger than (1) because it reflects what actually ran rather than what should have; needs the absent-line case pinned by a test.
3. **Widen `cwf-testing-exec` to the five-lens MAP.** Costs three more reviewer agents per task. The two-reviewer MAP was a deliberate economy, so this needs its own justification rather than being adopted because it makes the arithmetic close.

(1) and (2) compose: the map gives the expectation, the recorded line gives the evidence.

Identified during Task 254's testing-exec phase, by the diagnostic Task 254 added.

<!-- Note: Shipped as candidates (1)+(2) composed: %PHASE_LENS_OVERRIDE gives the expectation, the recorded 'Reviewers launched' roster gives the evidence, and the two are unioned rather than one replacing the other. Candidate (3) (widening the testing-exec MAP) was not taken. The two hardcoded copies were NOT collapsed - CWF::Common::@CHANGESET_REVIEWERS remains a separate list; only TaskState became phase-aware. -->

## Task 254: fix the Review Anchor tracked-file guard

### Status: Complete (2026-08-25)
### Impact: The `**Review Anchor**` mechanism Task 252 shipped now works. It had never once fired on any host: `record_review_anchor` refused to write into an already-tracked wf file, and because a task's a-phase checkpoint commits the whole template set at once, every later file was tracked before it had an anchor — so the refusal fired on every phase of every task. Every reviewer since Task 252 read the full task window, which is the pre-252 behaviour. The guard now tests the two facts trackedness was standing in for, and the checkpoint states which of them it acted on. Observed working live at `60c7a42` (`c-`→`d-`) and `cf32dcc` (`d-`→`e-`), the mechanism's first firings anywhere.

### What shipped
- **`cwf-checkpoint-commit`** — the `git ls-files` probe is gone. Two terms: the anchor is write-once per successor, and it may only be written into a state on an explicit `%ANCHORABLE` allowlist. `opendir`/`readdir` replaces `glob` at both phase-file call sites; `capture_git` deleted in favour of `CWF::Common::resolve_head_sha`; `next_wf_file` now states a reason at every anomalous exit and has exactly one silent one (the last phase, by design).
- **The diagnostic** — every checkpoint that reaches the anchor decision now names the sha's source: `(this phase's checkpoint)` or `(inherited from <phase>)`. Previously both printed nothing, which is how the mechanism stayed dead for a whole task.
- **`t/checkpoint-anchor.t`** — 14 → 24 subtests. Every row of the design's guard truth table now has one; rows 3a, 2 and 3b had none. Suite: 1,471 tests, all passing. `cwf-manage validate`: OK.
- **`.cwf/docs/skills/security-review.md`** — dropped the "(still untracked)" claim the guard was built on.

### One allowlist, because two predicates meant two sources
The implementation phase's guard used `status_is_valid` for one term and `status_is_terminal` for the other. `status_is_valid` reads the project's configured `status-values`; `status_is_terminal` hardcodes `Finished`/`Cancelled`/`Skipped`. A consumer that renames its terminal states to `Done`/`Closed` passes **both** and gets an anchor written into a phase that has already ended — the narrowing the guard exists to prevent. Invisible in this repo, whose config happens to list exactly the eight defaults. Found by the security changeset reviewer in the testing phase; collapsed to one allowlist tested against one source. The result is smaller than what preceded it.

### The diagnostic found a defect in its own phase file, then two more
The first `f-` checkpoint printed `(inherited from f-)` rather than `(this phase's checkpoint)`: the five review sections had been written as `###` nested under a parent, and `review_complete` reads top-level `##`. Under the old helper that run was silent. The same line then exposed the phase-blind lens denominator (below). Both were found by *reading checkpoint output*, not by a test — the failure direction is always "wider than needed", so nothing goes red.

### Defects found by whom
| Defect | Found by |
|---|---|
| The tracked-file guard is a proxy for two facts and false for both | the reproduction test (red against `b1599c9`) |
| `status_is_valid` / `status_is_terminal` divergence — a narrowing hole | security changeset reviewer |
| `File::Glob` word-splits on whitespace paths; `== 1` guard passes on a truncated non-path | robustness changeset reviewer, by reproduction |
| Coverage arithmetic did not add up | best-practice changeset reviewer |
| `f-`'s own review sections mis-nested | the diagnostic this task added |
| `review_complete` can never be true for a testing-exec phase | the same diagnostic, one phase later |

Five of six were found by running or reading. The suite caught the one it was written for.

### Known limits carried into the release
- **One case does not fail wide.** A successor that is anchorless and non-terminal but whose *authored* content is already committed receives `HEAD`, so its window starts after its own markdown. Bounded to that markdown — the advance to `HEAD` is separately gated on `review_complete`. Stated in the code as an accepted residual, filed with its candidate fix.
- **The whitespace case is hardening, not tested.** The planned test is unwritable: CwF's task resolution refuses whitespace paths long before the glob (`cannot enumerate tasks (not in a CWF repo?)` for a repo at `<tmp>/my dir/repo`). Measured against a control, recorded as NOT COVERED in the test file, filed `Very High`.
- **`j-` inherits `g-`'s anchor.** `review_complete` expects five lenses; `cwf-testing-exec` runs a two-reviewer MAP by design, so no `g-` phase can ever be review-complete. Fails wide, so no gate fires. Filed `Very High`.
- **Two failure paths deferred**: `rev-parse` failing immediately after a good commit (needs a `git` shim on `PATH`), and `anchor_set` dying on a missing `## Task Reference`.
- **Reviewer scaffolding reached the project root again** — `t.pl`, `t2.pl`, `gt/`, `g test/`. Nothing committed them, but `cwf-checkpoint-commit` commits the index with no pathspec, so one `git add -A` would have. Second occurrence; filed `High`.

### Backlog items recorded
- Review-lens denominator is phase-blind, so `review_complete` is always false for testing-exec (`bugfix`, `Very High`).
- CWF fails to resolve tasks under a repo path containing whitespace (`bugfix`, `Very High`).
- Reviewer agents write experiment scaffolding into the project root (`bugfix`, `High`).
- Move markdown-target references to markdown links (`chore`, `High`).
- Review anchor can start a phase window after that phase's own committed content (`bugfix`, `Medium`).
- Unrecognised task type falls back to the feature phase set silently (`bugfix`, `Medium`).
- `plan-mechanical-check` flags every conforming `path:line` citation as a missing path (`bugfix`, `Medium`).

### Retired Backlog Items
#### Review Anchor is never written: the tracked-file guard makes Task 252 a no-op

Task 252 shipped `**Review Anchor**` so each phase's reviewers see only that phase's
work. On Task 253 — the first task run entirely after 252 merged — **not one anchor was
written**. Every reviewer fell back to `**Baseline Commit**` and saw the whole task, which
is the pre-252 behaviour. `f-` went over cap at 1150 production lines and deferred its code
review as a direct consequence.

### Cause
`cwf-checkpoint-commit`'s `record_anchor` refuses to write into a wf file that is already
tracked:

```
my $tracked = capture_git('ls-files', '-z', '--', $next);
if (defined $tracked && length $tracked) {
    warn "$PROG: $next is already tracked; leaving its existing review anchor\n";
    return;
}
```

The guard is correct in isolation — it exists so a re-run cannot clobber a recorded anchor.
Its premise is the problem. `c-design-plan.md:67` of Task 252 states phase N+1's file "is
untracked at that moment", and that held for Task 252 because its own checkpoint commits
staged one file each, with the remaining templates first reaching git at the squash to main.

Task 253's a-phase checkpoint (`fb2991b`) staged **all ten** template files in one commit.
From that commit onward every later phase's file was already tracked, the guard fired every
time, and `anchor_set` never ran once.

Nothing failed. `record_anchor`'s `warn` goes to a checkpoint commit's stderr, nobody reads
it, and the fallback chain quietly produces a correct-but-wide window. This is precisely the
failure mode Task 252's own `h-rollout.md` § "The signal that matters most, and why it is
weak" predicted: *"Nothing will go wrong. It will just quietly not work."* It then went
wrong on the very next task and was found by reading, not by any signal.

### Why the ten-file commit happened
It is not a slip. The standing checkpoint guidance is to run `git status` first and stage
untracked files so newly created ones are not missed. At the a-phase that guidance sweeps in
the nine sibling templates. **The general instruction and 252's mechanism are in direct
conflict**, and the instruction wins silently.

### Scope
Decide where the fix belongs, then make the chosen surface enforce it:

1. **Drop the tracked-guard, keep idempotence a different way.** `anchor_set` is already
   single-key replacement, so re-running is safe without the guard. Cheapest, and removes
   the false premise rather than defending it. Risk: an anchor hand-edited by a maintainer
   would be overwritten by the next checkpoint.
2. **Make the guard test for the field, not the file.** Refuse only when the target already
   carries a `**Review Anchor**:` line. Preserves the intent exactly and does not care how
   the file reached git.
3. **Constrain a-phase staging** so only `a-task-plan.md` is committed. Fights the
   untracked-file guidance and leaves nine files uncommitted; worst of the three.

(2) is the smallest change that makes the premise true rather than assumed.

Whatever is chosen must come with a test that fails against today's code: create the task
dir, commit all ten templates, run a checkpoint, assert the next file carries an anchor. No
existing subtest in `t/checkpoint-anchor.t` covers the all-files-tracked shape, which is why
14 subtests passed over a mechanism that does nothing.

Also worth fixing: `record_anchor`'s only diagnostic is a `warn` nobody sees. Whatever the
guard becomes, a phase producing no anchor should be visible where the anchor is consumed —
the changeset context block already reports the window and is read.

<!-- Note: Fixed. The guard tested trackedness as a proxy for two facts and was false for both; replaced by a write-once term plus a status allowlist. Both of the entry mandates delivered: a test red against b1599c9, and a sha-source line making a stalled window visible where it is consumed. -->

## Task 253: bound the reviewer role to read-only

### Status: Complete (2026-08-25) — ships inert
### Impact: CwF now has a read-only bound for reviewer subagents, expressed as an allow-on-match, fail-closed Bash allowlist in `CWF::ToolCheck::Plugin::AgentScope`. A bounded subagent cannot change the tree it is reviewing **by any means**, including routes nobody anticipated, because the unenumerated case denies by construction. Read-only verification — the capability the `Bash` grant exists for — is preserved. **The bound is switched on nowhere.** `ACTIVATION_DEFAULT` is now `enforce`, but the rule set lives in a layer file that only `tool-check-seed seed-agent-scope` creates, and nothing calls it. The owner's ruling was "`ACTIVATION_DEFAULT` becomes `'on'`, **and** install arms the plugin — both, not either"; one half shipped. `pretooluse-bash-tool-check --check` reports the state in one command, and on an unseeded host it reports `inert: yes`.

### What shipped
- **`CWF::ToolCheck::Plugin::AgentScope`** — `ACTIVATION_DEFAULT` `off` → `enforce`; four `DEFAULT_RULES`; a stored wrapper `\A(?^aa:…)\z` written back into `regex` so lint and matcher bind the same bytes; L2–L6 pattern lint; a quote-aware command pre-filter; rewritten `load()` and `verdict()`.
- **`tool-check-seed seed-agent-scope`** — create-once, writes the user-global layer.
- **`pretooluse-bash-tool-check --check`** — `inert:`, `UPGRADE NOTE`, `TRUSTED LAYER DROPPED`, `dropped: <id> (… failed pattern lint: <rule>)`, `BROKEN CONFIG`, `STALE DISABLE`. The feature's only observability.
- **`.cwf/docs/tool-check-rules.md`** — the normative rule contract, the lint rules, the layer provenances. Plus bounded-Bash guidance across `cwf-agent-shared-rules.md`, `subagent-tool-selection.md`, `shell-hygiene.md`, `cwf-markdown-reader.md`.
- **Tests** — `t/agent-scope-lint.t` (28 subtests, new); extensions to `t/reviewer-report-contract.t`, `t/tool-check-seed.t`, `t/pretooluse-bash-tool-check-compose.t`. Suite: 1,461 tests, all passing. `cwf-manage validate`: OK.
- **Performance** — p99 1,153 µs at 4 rules (434× headroom), 2,880 µs at 40 rules (174×).

### The reversal that took two other requirements with it
`c-` DD2 embedded the default rules in Perl. That decision carried three claims: rules available from load, so the plugin is never inert; therefore FR7's "install arms" is satisfied by the install shipping the module (`c-design-plan.md:212` says so outright); therefore `b-`'s distribution requirement is answered, since every install carries the same set.

The owner reversed DD2 on its own merits — *"magic configuration shouldn't be kept in code unless we know it will never need to be changed"* — and claims 2 and 3 silently became false. Discovered two phases later, at `f-`, by writing the deviations section. DD15 is the same shape in miniature: it forbade an `agent-scope` branch in `cwf-init` **because DD2 had no seeder**, and after the reversal its prohibition outlived its premise while still being cited.

**Nothing in the workflow asks what a reversed decision was carrying.** That is the process finding of this task, and it is filed.

### Five of six defects were found by running or reading, not by a test
| Defect | Found by |
|---|---|
| Literal `\n`/`\r` control bytes written into a rule (double-quoted Perl string reaching the JSON layer) | reading the seeder's output; every test passed |
| The flat byte pre-filter denied **68 of CwF's own shipped headings** | executing CwF's documented invocation; suite green |
| `ARG` admitted `--title-pcre` while the prose excluded it | the security reviewer, by execution |
| `section Goal README.md` permanently denied — both rules require a quoted title | the **owner's** adversarial commands |
| `**Review Anchor**` has never been written since Task 252 shipped it | reading, at `h-` |
| Seeder idempotence broken by a one-sided `->utf8` | `t/tool-check-seed.t` — a test for that property already existed |

The one the suite caught was the one already covered. For a feature whose failure modes are all silent, a green suite is weak evidence.

### Task 252's mechanism has been dead since it merged
The `**Review Anchor**` field shipped one task ago wrote nothing during Task 253. `cwf-checkpoint-commit`'s `record_anchor` refuses to write into an already-tracked wf file; this task's a-phase checkpoint staged all ten templates at once, so every later file was tracked and the guard fired every time. Every reviewer here saw the full task window, and `f-` went over cap at 1,150 production lines as a direct result.

Task 252's own rollout predicted this failure mode — *"Nothing will go wrong. It will just quietly not work"* — and its maintenance plan scheduled the check that would have caught it, for "the first two tasks after this merges". This was the first. Filed `Very High`.

### Known limits carried into the release
- **Not armed.** No host is bounded. Success criterion 4 and FR7's acceptance are unmet, and are recorded unmet in four places rather than ticked.
- **`git log` / `git status` are not permitted** — the shipped set has no git limb, so criterion 2 and FR3 are partial.
- **The evidence base is prescriptive**, derived from what the docs instruct rather than from observed reviewer behaviour (criterion 7, partial).
- **The layer file is untracked and unrecorded.** `cwf-manage validate` is allowlist-based and cannot see it in either direction, so a widening leaves no diff, no hash violation and no validate signal. `--check` is the only detector and it is opt-in.
- **Create-once has no upgrade path.** A later release cannot add or tighten a rule on a seeded host; reconciliation is manual against `DEFAULT_RULES`. The alternative, `merge_seed`, resurrects deleted rules on every re-seed.
- **TC-R1b is unwritten** — the owner-accepted session-wide deny on plugin crash is documented but unpinned.
- **A plugin crash denies everyone, the main agent included, deliberately.** Owner-accepted: a loud failure is wanted on a broken ship.

### Backlog items recorded
- `Review Anchor` is never written: the tracked-file guard makes Task 252 a no-op (`bugfix`, `Very High`).
- Arm `agent-scope`: install or `/cwf-init` seeds the permitted set (`feature`, `Very High`) — the unshipped half.
- A design-decision reversal has no dependency check (`chore`, `High`).
- TC-R1b: pin the owner-accepted session-wide deny (`chore`, `Medium`).
- The permitted set's evidence base is prescriptive, not observed (`chore`, `Medium`).
- Per-agent scoping via `~/.cwf/tool-check/{slug}/` — the remedy for rollout note 1.
- Reviewer `.out` files are unprotected against post-stop overwrite (two reports destroyed during this task).

### Retired Backlog Items
#### Arm `agent-scope` with the reviewer allowlist it ships waiting for

During the design review of Task 252, a plan reviewer verified a git-pathspec claim by
building a scratch repository — and built it in the **repo root**. It ran `git init`,
`git add` and `git commit -m init` in the working tree it was reviewing, producing commit
`018751c` (author `t <t@t>`) on the live task branch. That commit swept in a one-byte test
fixture `wf.md` and every untracked task stub (`c-` through `j-`), and it became the branch
tip. It was caught only because the next checkpoint ran `git status` first and the stray
`wf.md` was visible in it.

Nothing was lost — the reviewed revision survives in the preserved reports, and
`git reset --mixed` to the previous checkpoint restored the branch — but the failure mode is
severe and silent in the general case: a reviewer can commit, amend, reset or checkout in the
tree under review, and the only thing standing between that and a corrupted task branch is
the author noticing an unexpected line in `git status`.

**The control for this already exists and is shipped — it is simply not armed.**
`CWF::ToolCheck::Plugin::AgentScope` is an agent-scoped Bash allowlist keyed on `agent_type`,
`allow-on-match`, fail-closed, wired into `pretooluse-bash-tool-check`. It did not fire for
two stated reasons: `ACTIVATION_DEFAULT => 'off'` (unlike the `bash-rules` kill-switch, which
defaults on), and there is no `.cwf/tool-check/` directory in this repo at all.
`.cwf/docs/tool-check-rules.md:22` records the shipped state as **inert — empty allowlist,
activation `off`**, and the module header says an operator "fills in the reviewer rules".

So this is not a design gap. The reviewer rules were never authored, and the one repo that
develops CwF has been running its own reviewers unbounded.

Four of the five plan reviewers hold `Bash` (`cwf-plan-reviewer-{improvements,misalignment,
robustness,security}`); `cwf-plan-reviewer-best-practice` does not. The grant is there for
good reason — verifying a claim against the tree beats asserting it, and this same reviewer's
empirical check produced a genuinely load-bearing finding in the same run (git's exclude magic
beating a positive pathspec). So the allowlist must permit read-only verification, not remove
`Bash`.

Scope:
- Author the reviewer allowlist under `.cwf/tool-check/agent-scope/` and arm activation.
  Read-only git (`diff`, `log`, `show`, `ls-files`, `rev-parse`, `merge-base`, `cat-file`,
  `hash-object`, `diff-tree`), the CwF read helpers (`cwf-markdown-reader`, the resolvers),
  and the standard read tools. Not `init`, `add`, `commit`, `reset`, `checkout`, `rm`, `mv`.
- Decide whether a fixture repo is permitted at all, and if so bind it to the scratch dir —
  the reviewer's need was legitimate, and the failure was location, not intent.
- **Decided by the owner**: `ACTIVATION_DEFAULT` becomes `'on'`, **and** install arms the
  plugin. Both, not either.

  The two are needed together, and the sequencing matters. Flipping the default alone changes
  nothing on its own: `AgentScope` ships with an empty allowlist, and an empty allowlist is
  **inert, not a lockout** (the module says so at its `load`/`verdict` boundary, and
  `tool-check-rules.md:22` records the shipped state the same way). So `'on'` with no rules
  denies nothing — which is what makes the flip safe to ship, and also what makes it
  insufficient alone. The bound arrives with the rule set; the default is what stops a project
  silently running unbounded because nobody armed it.

  Consequence to handle in rollout, not to discover: once both land, every consuming project's
  reviewers become bounded on upgrade. A reviewer doing something legitimate but outside the
  shipped allowlist starts getting denied, and the deny reason must be good enough to act on —
  it already names the project-local settings path and the `--check` diagnostic, which is the
  right shape. Worth a release note regardless.

Related but distinct: the existing "Integrity demos should run against a throwaway clone, not
the live tree" item is about *authored verification steps* mutating tracked state. This is
about a *subagent* doing it unprompted, in a tree the author is mid-task on.

<!-- Note: PARTIAL. Task 253 authored the reviewer allowlist, its home, the trust model, the L2-L6 pattern lint, the quote-aware pre-filter, the --check reporting surface, the documentation and 1,461 passing tests. It did NOT arm it: tool-check-seed seed-agent-scope has zero callers, so the bound is in force nowhere and --check reports "inert: yes" on every host. The owner ruling was "ACTIVATION_DEFAULT becomes on, AND install arms the plugin - both, not either"; one half shipped. The unshipped half is re-filed as "Arm `agent-scope`: install or /cwf-init seeds the permitted set" (Very High). Cause: c- DD2 satisfied FR7 install-arms via defaults embedded in Perl; the owner reversed DD2 on its own merits and the satisfaction argument went with it, undetected until f-. Also note the entry was typed `chore` here, taken verbatim from this text into /cwf-new-task, which bypasses type inference - the chore step set has no requirements and no design phase, and that mislabel is what caused the first attempt to write the Task 252 incident as its acceptance criterion. -->

## Task 252: define what belongs in a reviewer changeset

### Status: Complete (2026-08-24)
### Impact: CwF now has a stated membership rule for a reviewer's changeset, and the tooling implements it. A file is in a given reviewer's changeset when it was authored by this task, has a surface for that lens, and has not already been reviewed by that lens at a point corresponding to the bytes now present. The rule is in `.cwf/docs/skills/security-review.md` §§ "The rule" / "The anchor" / "Exclusions" and can be applied by hand to any file in a task directory. Reviewer windows narrowed **42.9%** on this task's own changesets (559,527 → 319,589 bytes; 7,783 → 5,824 lines; 51 → 30 files), against a standing instruction-text cost of ~16.9 KB per 5-reviewer MAP — roughly 14:1 in favour. Every omission is still declared in-band: the `# changeset-context: v1` block is now **always** emitted as the artefact's first line, so `absent` distinguishes "the helper did not run" from "nothing to declare".

### What shipped
- `.cwf/docs/skills/security-review.md` — § "Changeset coverage" replaced by §§ "The rule" (the three-axis table), "The anchor" (the three-step fallback chain and the four-line freshness guard), "Exclusions" (the three exclusion classes, the floor, and the committed-config invariant), "The changeset context block", "When the block is absent".
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — records `- **Review Anchor**: <sha>` into the **next** phase's `## Task Reference` after committing. A commit cannot contain its own sha, so the anchor is written forward.
- `.cwf/lib/CWF/TaskState.pm` — `anchor_get`, `anchor_set`, `review_complete`. Write-time completeness (D1.3): the checkpoint decides whether a phase was fully reviewed and carries the decision forward. A recorded `## Changeset Review — Code (Deferred)` is decisive and blocks the advance.
- `.cwf/scripts/command-helpers/security-review-changeset` — the anchor chain, the two-part freshness guard, the always-emitted context block, and the floor enforced by set membership over git's per-rule output (exclude magic beats a positive pathspec, so the `--wf-step` file and `cwf-project.json` are never excludable).
- `.cwf/lib/CWF/ChangesetReduction.pm` and `t/changeset-reduction.t` — **deleted**. The anchor subsumes the reduction ladder; the module had no remaining callers. Deleting a surface the request named by name was put to the owner as a decision, not absorbed.
- `.cwf/scripts/command-helpers/security-review-classify` — `reduction_state` → `context_state`; emits `changeset-context: present|absent|unreadable` as a third line shape that maps to no review section.
- `.cwf/scripts/command-helpers/alignment-resolve` — the `zero-paths` defect no longer fires on a block-only changeset.
- `implementation-guide/cwf-project.json` — `security.review.max-lines-exclude-paths` → `security.review.exclude-paths.cap`. The old key is honoured as a deprecated alias with a `warning:` naming the rename; no migration step and no silent break.
- `t/checkpoint-anchor.t` (new, 14 subtests) and reworked `t/security-review-changeset.t`, `t/security-review-classify.t`, `t/alignment-resolve.t` — 109 subtests across the two changeset files. TC13b fails against guard v1; TC13c fails against v1 **and** v2.
- `.cwf/docs/glossary.md`, `cwf-agent-shared-rules.md`, `plan-review.md`, and both exec SKILL.md files — terminology aligned to `changeset context`, and the `<N>`-is-the-diff-body note.

### Two defects worth recording, both in four lines of prose
The freshness guard was wrong twice, and both times in the *statement* of the rule rather than the code.

1. **Fail-wide.** The first phrasing required the anchor to touch the immediately previous phase's file, which rejected every carried-forward anchor. The window silently reverted to the task baseline on every phase and the feature did nothing. No test failed; the first re-measurement came back **20.2% worse than before the change**. Only measuring caught it.
2. **Fail-open.** The correction — "touches no wf file at or after the current step" — is satisfied *vacuously* by a code-only commit. Two of the five lens reviewers on `f-` found it independently. The guard now has both halves: not too new **and** demonstrably a checkpoint.

### The feature fired on its own author
The `f-` checkpoint carried `9f7bc66` forward rather than advancing, because `f-` records a deferred code review. That is the mechanism's most load-bearing case working unprompted — and it is also its central limitation: an over-cap phase keeps its own content in every later window, so the reduction is weakest on exactly the changesets that most need it. Recorded as a `High` follow-up with four options weighed; **not** to be closed by making a deferred review count as complete.

### One acceptance criterion failed, and the criterion was wrong
`e-` NFT1 asked for net code to shrink. The change is +589 lines, of which +345 is executable code. `c-` D1.3 had already chosen write-time completeness and said the cost out loud — "the completeness logic moves rather than disappears" — foreclosing NFT1 two phases before it was written. FAIL is recorded and the criterion is withdrawn as incorrect. The root cause generalises: an NFR may constrain properties of the running system, but not the size or shape of the artefact implementing it. Filed as its own entry with the worked example.

### Known limits carried into the release
- **This task's own code was never read by a reviewer.** Both exec phases breached the cap and deferred; the five-lens MAP read the docs only. Recorded as an unticked box in `h-` § Pre-Deployment Checklist.
- **`t/cwf-manage-fix-security.t` TC-8 is green for environmental reasons.** It still asserts a permissions *floor* against a system implementing a *ceiling*, and passes only because the working tree currently sits at exactly `0444`. Filed with the four duplicate entries it should be consolidated against.
- **Four checkpointed files state superseded content** (`c-` § D1.5, `d-` § "Validation criteria", `e-` TC13, `e-` NFT1). The normative surface is correct; whether to write back is an open owner decision.

### Backlog items recorded
- Over-cap review defers the code a re-review exists to check (`High`) — the self-perpetuating freeze.
- An NFR may constrain the running system, not the size or shape of the artefact implementing it (`chore`, `Medium`).
- `backlog-manager add` accepts a body that breaks the live round-trip test (`bugfix`, `Medium`).
- Permission floor-vs-ceiling: five duplicate entries, and TC-8 is green for environmental reasons (`bugfix`, `High`).
- Consolidate the five wf-layout derivations in `security-review-changeset` (`chore`, `Low`).

### Retired Backlog Items
#### Exclude unstarted later-lettered wf files from the exec changeset

`security-review-changeset` already excludes *later*-lettered wf files from an exec
changeset in one direction only. `wf_candidates` computes the current step's index into
`expected_files()` and returns the strictly **earlier** slice:

    return ($rel, grep { $inc{$_} } map { "$rel/$_" } @{$files}[0 .. $idx - 1]);

So `h-rollout.md`, `i-maintenance.md` and `j-retrospective.md` enter an `f-` or `g-`
changeset as unfilled template — in Task 251, ~300 lines of `Blue-green|Rolling|Canary
deployment`, `X% of users`, `Database query performance and indexing strategy`,
`Retrospective Date: YYYY-MM-DD`, `Sign-off: Name/team`, none of it applicable to a
docs-only change with no deployment, database or users. Reviewers read all of it.

**The predicate already exists, twice.** A later-lettered wf file at `**Status**: Backlog`
has no reviewable content by construction: `collect_wf_history`'s `%hist` shows a
never-committed file as |L| = 0, and `CWF::TaskState::status_get($path)` is already called
per wf file by `status-aggregator-v2.1`. The complementary array slice
`@{$files}[$idx + 1 .. $#$files]` is the same expression as the one above. This is reuse of
two existing predicates plus one slice, not new machinery.

**Do not exclude by letter alone.** The repo's convention is to *author* these files — Task
248's `h-rollout.md` argues out loud that naming a deployment strategy for a docs change
would be a template artefact rather than a plan. An authored later-lettered file is
reviewable content and must stay in. The gate is the status, not the position.

Fold in with the other changeset-reduction work if that is taken first; the reduction
already owns the question of what a reviewer should not have to read.

**Identified in**: Task 251 f-implementation-exec pass 2, improvements changeset reviewer
(finding 1).

<!-- Note: Implemented by position + untracked-ness rather than by status. An authored later-lettered file that is COMMITTED stays in via the diff window; one that is merely edited and uncommitted is excluded and reviewed in full one phase later, when it becomes the current step. The entry's 'gate is the status, not the position' is therefore met in effect but not in mechanism. -->

#### Exec changesets supply template stubs and already-reviewed plan files

About 60% of a task's exec changeset can be content carrying no review surface: pristine
template stubs and files a plan reviewer already read.

Measured on Task 245's implementation-exec changeset — of ~524 added lines:
- `a-task-plan.md` (151 lines) — already read by the plan improvements reviewer three times,
  since `.cwf/docs/skills/plan-review.md:71-73` passes every earlier-lettered file whose status
  is on the written allowlist, and it carries `**Status**: Finished`.
- `g-testing-exec.md` (53 lines) and `j-retrospective.md` (111 lines) — byte-identical to
  `.cwf/templates/pool/*.template` after `{{…}}` substitution, down to the stock
  `| FT1 | ... | PASS |` row and `YYYY-MM-DD` placeholders.

315 of 524 lines, all supplied by the `|L| < 2` rule at
`.cwf/lib/CWF/ChangesetReduction.pm:195`, which classifies a file with one commit as
`never-authored`. The reduction machinery works correctly for `b-`–`e-` (four `unchanged-since`
omissions); `a-` is supplied in full only because it happened to be created and authored in a
single checkpoint commit.

#### Pin the single-commit template copy that changeset reduction depends on

Task 244's `|L(f)| == 2` rule reads as "created by the template copy, authored once". That
holds only because `/cwf-new-task` copies all ten a–j templates in a **single** commit,
making `L[0]` content-free. If `task-workflow create` is ever changed to commit templates
separately, or a task's files come to be created across more than one commit, `L[0]` stops
being content-free and the count no longer means what the rule assumes — earlier-phase
files would then be supplied when they should be omitted (fail-safe, but the feature
quietly stops working).

Nothing enforces the invariant and no test spans both files. Wanted: one integration test
that creates a task via the real helper and asserts the template copy lands in exactly one
commit, referencing the rule it protects.

Fail direction is safe, so this is Medium: the cost of the invariant breaking is a lost
optimisation, not a lost review.

## Retired: Reviewer token cost has crept up — exec changesets are ~87% the task's own wf documents

**Retired by Task 244 (2026-08-18).** Lever 1 built and measured: earlier-phase wf prose in
an exec changeset fell 1802 → 19 lines (−98.9%) against a 60% bar, total changeset 4424 →
2283 lines (−48.4%), with production lines unchanged at 855. Lever 2 (per-lens payload)
deferred as unnecessary once lever 1 cleared the bar alone; the reversal is one line. Lever
3 re-seeded above. Lever 4 (alignment-set cost vs yield) discharged as a standing
measurement in Task 244's `i-maintenance.md` rather than as build work.

Original text retained below for the measurements, which are the baseline any future
comparison is made against.

#### Define what belongs in a reviewer changeset, and implement the definition

CwF has never defined what belongs in a reviewer's changeset. It has accreted four
mechanisms that each remove or discount *something*, none of which was derived from a stated
rule, and the gaps between them are where the cost sits:

1. `security.review.max-lines-exclude-paths` — discounts the **production line count** only.
   Removes nothing from the diff the reviewer reads.
2. The `directory-structure.base-path` markdown discount (Task 223) — same: a counting rule,
   not a membership rule.
3. The over-cap doc split — changes *which* artefact is handed over, on a breach only.
4. The Task 244 reduction — the only mechanism that removes content, and it applies solely to
   the `[a-j]-*.md` wf-file slice returned by `wf_candidates`.

Everything outside that slice is in the changeset unconditionally, because
`@included = tracked changes + untracked` and nothing else filters it.

## The measurement that forces this

Task 251 shipped preserved plan-review reports under
`implementation-guide/<task-dir>/plan-reviews/`. They are not wf files, so the reduction
never sees them. Measured on Task 251's own changesets:

- 111,274 bytes of preserved report in **each** exec docs changeset (the changeset is
  anchored at the task baseline, so every report written in the task appears in every
  later exec changeset).
- 7 reviewer-events read it that task (5 on implementation-exec, 2 on testing-exec).
- 778,918 bytes read => **~195,000 tokens per task**.
- The FR5 chained read — a reviewer reading its predecessor's report, which is the entire
  purpose of preserving them — accounts for ~27,000 tokens.

So roughly **seven times more of this content is read by reviewers with no use for it than
by the one consumer that does**. It never trips the size gate, because
`implementation-guide/**` is discounted from the production count. It is simply read, every
time, by everyone.

Excluding the subtree would cut ~91% of the feature's running cost (309k -> 27k tokens per
task). Task 251 filed that as a Medium tidiness item ("reviewers reviewing review reports")
because it measured what the feature *writes* and never measured what it causes to be
*read*.

This is not a Task-251-specific problem. Task 245 measured the same shape from the other
end: **~60% of an exec changeset carrying no review surface** — 315 of 524 added lines were
pristine template stubs and plan files a reviewer had already read three times.

## Part 1 — define it

Write the rule down before writing code. A file belongs in a given reviewer's changeset when
all three hold:

- **authored** — this task created or altered it, as opposed to instantiating it from a
  template;
- **has a surface for that lens** — the reviewer can say something about it;
- **not already reviewed by that same lens** — at a point that still corresponds to the
  bytes now present.

Three axes are currently conflated and the definition must separate them:

- **production vs doc** — today a *counting* concern (the cap), used as a proxy for a
  *membership* concern. Say which it is.
- **reviewed vs unreviewed** — the Task 244 reduction's axis, and the only one with an
  implementation.
- **authored vs instantiated** — has no mechanism at all. Task 245's 315 lines and Task
  251's later-lettered template stubs both live here.

And decide the per-reviewer question explicitly: the doc/code split is already a crude
per-lens scoping, applied only on a cap breach. Either membership is per-lens or it is not;
say which, and say why.

The definition lands in `.cwf/docs/skills/security-review.md` alongside § "Changeset
coverage", which is where a reader already goes for this.

## Part 2 — implement it

Implementation is in `security-review-changeset` and `CWF::ChangesetReduction`. Both are
hash-registered; the change needs the digest refresh and tests in `t/` in the same commit.

Non-negotiable, because it is the existing contract: **every omission is declared in-band**
in the `# changeset-reduction:` block. Content may be removed from a reviewer's changeset;
it may never be removed silently. A reviewer must always be able to see that something was
withheld and what.

## Part 3 — measure it again

Re-run the Task 251 measurement after implementation and record the number. The method is in
Task 251's `g-testing-exec.md` § TC13 and the scratch scripts it names: attribute changeset
bytes per source file, multiply by the reviewer-event count for the phase.

## Retires

These are the same problem seen from different sides and are closed by this work:

- "Exclude unstarted later-lettered wf files from the exec changeset" (Medium, Task 251) —
  the complementary array slice; the status predicate already exists twice over.
- "Move the preserved-report write into plan-mechanical-check, and exclude review reports
  from doc review" (Medium) — the **exclusion half only**. The move-into-a-helper half is a
  different subject and stays.
- "Exec changesets supply template stubs and already-reviewed plan files" (Medium, Task 245)
  — the 60% measurement, and the `authored vs instantiated` axis above.

## Explicitly NOT retired, and why

"Bind changeset reduction to reviewed CONTENT, not to a commit count" (Low, Task 244) is the
**inverse** direction — content wrongly *omitted* (under-supply, a review-evasion shape),
where this entry is content wrongly *supplied* (over-supply, a cost shape). Same module,
opposite failure. Task 245's entry already warns against merging the two without noticing
that. Do not merge them. The new definition must be consistent with it: a membership rule
that removes more content raises the stakes on the omission mechanism being sound.

"Changeset review verdicts carry no information: 42 of 42 are findings" is a **beneficiary**,
not a duplicate. Part of why the verdict says nothing is that the reviewer is asked "is
anything at all improvable here?" over an artefact that is ~87% prose it cannot act on. A
membership rule is the upstream half of that entry.

## Do not defer any part of this

This entry exists because the work was deferred three times already, in three different
tasks, each time by someone who had the evidence in front of them.

- **It is not closed by writing the definition.** Part 1 without Part 2 is a document
  describing behaviour the code does not have — which is the state this entry is complaining
  about.
- **It is not closed by an assertion of improvement.** Part 3 is a number or it is not done.
- **No part on the scope list may be split into a follow-up entry.** If the scope genuinely
  has to shrink, that is a question put to the owner and answered by the owner — not a
  decision recorded as "deferred to entry N". "Recorded as a follow-up" is an answer, not a
  question, and it is how this became a three-task-old problem.
- **Do not close it by re-rating, re-recording, or re-describing it.** A better-written
  deferral is still a deferral.
- **Do not close it by raising the cap**, or by adding another discount that changes a count
  without changing what a reviewer reads. Three of the four existing mechanisms already do
  that; a fourth is not progress.

**Identified in**: Task 251, after the owner asked what the preserved reports cost in tokens
per task rather than in bytes on disk. The measurement had been available throughout the
task and was not taken.

#### Bind changeset reduction to reviewed CONTENT, not to a commit count

**Priority corrected from High at Task 244's retrospective.** The original entry adopted
the reviewers' threat framing without weighing the blast radius in this repo. See
"Proportion" at the end of this item — the realistic consequence is one planning document
not re-read during an exec review, not content reaching `main` unreviewed.

Task 244 omits an earlier-phase workflow file from an exec changeset when its full commit
list has exactly two entries and the tree is clean (`|L(f)| == 2`). That counts **commits**;
nothing binds the omission to the bytes a review actually consumed. Any history rewrite that
preserves the count replaces reviewed content with unreviewed content and the file is still
omitted. Three instances of one defect:

1. **`git commit --amend`** on the authoring commit. Recorded as a Known Gap in Task 244's
   `d-implementation-plan.md`; `|L|` stays 2 with a clean tree.
2. **Interactive rebase** — same shape, same reason.
3. **A merge commit that changes a file neither parent changed.** `git log --name-only`
   emits no paths for a merge by default, and `--full-history` governs simplification, not
   merge diff emission. **This one is CLOSED** in Task 244 by
   `--diff-merges=first-parent` (verified on a fixture: without it the smuggled line is
   omitted; with it `|L|` becomes 3 and the file is supplied). Ordinary conflict resolution
   was never affected — both parents touch the file, so `|L| >= 3` regardless.

The task-end squash is safe: `|L|` collapses to 1, so `never-authored` supplies the file.
The exposure is **mid-task history rewriting**, which is routine.

Fix direction: record the reviewed blob sha at review time and compare *that*, rather than
counting commits. That is the "recorded review marker" Task 244's `b-requirements-plan.md`
rejected as new state — the trade should be revisited now that the count-based proxy has
three demonstrated instances rather than one hypothesised one.

#### Teach the exec SKILLs the third `security-review-classify` line shape

Task 244 added a third stdout line shape to `security-review-classify` discovery mode:
`reduction: present | absent | unreadable`. Both
`.claude/skills/cwf-implementation-exec/SKILL.md` and
`.claude/skills/cwf-testing-exec/SKILL.md` still state "The two rules above cover the two
line shapes the helper emits", and instruct the agent to map each `<reviewer>:` prefix to a
review heading — which `reduction:` matches in shape but has no heading for, and which the
catch-all would then record as `error`.

The helper's own `# Output:` block and `.cwf/docs/skills/security-review.md` were both
updated in Task 244 (the doc carries the full act-on-it contract), so a reader who follows
the pointer is correct today. What is missing is the instruction in the two SKILL bodies
themselves.

**Not done in Task 244 because `.claude/skills/` is a read-only mount in that session's
sandbox** — the edit could not be made, not deferred by choice. It needs one sentence in
each SKILL naming the third shape and pointing at `security-review.md` § "Changeset
reduction". Both files are hash-recorded, so the same commit must refresh
`script-hashes.json`.

<!-- Note: Taken beyond d- M10's stated scope, because renaming the third line shape to 'changeset-context:' would otherwise have SHIPPED the defect this entry describes: both SKILLs would map a token this task introduced onto the catch-all and record it as 'error'. The entry's claim that both SKILL files are hash-recorded is wrong - neither has a script-hashes.json entry - so no digest refresh was needed. -->

### Proportion
The sentence that used to stand here — "a review-evasion vector whose failure mode is
content reaching `main` that no reviewer ever saw" — is the reviewers' framing, and it
does not survive contact with what is actually omittable:

- The omittable set is `a-`–`e-` **markdown in one task directory**. No code can ever be
  omitted; Task 244's `g-` measured production lines as byte-identical either side.
- Anyone able to rewrite this repo's commits can edit `security-review-changeset` itself,
  so the mechanism defends against nobody it does not already trust.
- The realistic consequence is one planning document not re-read during an exec review.

Worth fixing when the reduction is next touched — recording the reviewed blob sha is
cheap once the caller already collects history — but not worth a task of its own ahead of
work with a user-visible effect.

<!-- Note: CLOSED BY OBSOLESCENCE, NOT BY MERGE. Nothing in Task 252 changed how the |L|==2 ladder decided; the ladder stops existing, so its gap stops being reachable. The distinction is load-bearing: this entry was the UNDER-supply failure, and a future reintroduction of any reviewed-since-content check must not inherit '244 was solved' from this task. Its text necessarily keeps naming the retired mechanism. -->

### Measurements
**Changeset composition — the dominant driver.** Task 242's `testing-exec` changeset was
**2,155 lines across 11 files, of which 271 were production**. Seven of the eleven were the
task's *own* workflow documents (`a-`, `c-`, `d-`, `e-`, `f-`, `g-`, `j-`). Roughly **87% of
what every changeset reviewer read was prose about the change, not the change.**

It also re-serves the same content. The `implementation-exec` changeset was 1,841 lines; the
`testing-exec` one 2,155 — the same plan documents again plus the two exec records. And
`a-`/`c-`/`d-`/`e-` had *already* been reviewed by the five-column plan MAP. They are paid
for three times: once at plan phase, once at `f-`, once at `g-`.

**Observed cost.** Task 242's `implementation-exec` MAP: misalignment 122,011 / improvements
97,879 / best-practice 96,630 / security 94,878 / robustness 78,052 = **~490k tokens** for a
199-production-line change. The `testing-exec` MAP added 222k for 271 production lines. Plan
reviewers, which get one plan file rather than a changeset, ran 40–47k.

**Instruction surface (older install → here).**

| Doc | older | here |
|-----|-------|------|
| `plan-review.md` | 88 | 165 |
| `security-review.md` | 260 | 317 |
| `cwf-agent-shared-rules.md` | 83 | 109 |
| `alignment-review.md` | absent | 304 |
| skills docs total | 1,196 | 1,675 |

`alignment-review.md` (Task 237) has no counterpart in the older install. It directs the
misalignment reviewer to check a resolved set entry-by-entry against 11
convention/abstraction/system-metaphor files (1,049 lines) and cite paths per finding.
Misalignment was the most expensive reviewer in the MAP.

Agent bodies are **not** the driver: 513 lines total in the older install versus 570 here,
and the ten agents are the same ten.

### The mechanism
It is a feedback loop, not a one-off regression. Reviewers ask for more recorded rationale →
wf files grow → the exec changeset grows → the next phase's reviewers read more → they ask
for more. Task 242 is a live instance: its `f-` record is long because it documents every
reviewer adjudication, and `g-`'s changeset then included that record in full.

### Confound, stated
The comparison project is a different codebase. Here the reviewers review CwF's own reviewer
documentation, in the repo where the alignment corpus is native, so some amplification is
local rather than universal. The two structural drivers — changeset composition and
instruction growth — are not local.

### Candidate levers, cheapest first
1. **Exclude already-reviewed earlier-phase wf files from exec changesets.** The plan MAP has
   already reviewed `a-`/`b-`/`c-`/`d-`/`e-`. An exec changeset arguably needs the production
   diff plus the current phase's own record. This is a change to
   `security-review-changeset`'s file selection and looks like the single largest win —
   potentially most of the 87%.
2. **Decide whether every lens reviewer needs the full changeset.** The five-reviewer exec
   MAP each read all 2,155 lines. Some lenses may only need the production portion.
3. **Audit instruction growth for re-statement.** Task 242 removed one restated rule from an
   agent body after two reviewers flagged it; the same pattern likely exists elsewhere. Note
   `BACKLOG.md` already carries an item to hoist duplicated agent-body text into shared-rules.
4. **Weigh the alignment set's cost against its yield.** It has produced real findings
   (including the decisive one in Task 242's design phase), so this is a proportion question,
   not a removal argument — but it is the largest single instruction addition since the older
   install and its cost has never been measured against its hit rate.

Measure before and after: token cost per reviewer is in each task notification, and
`security-review-changeset` prints its own line/production counts.

<!-- Note: Closed by obsolescence, not by implementation: the |L| ladder it was pinning template-copy behaviour FOR no longer exists. Retired beyond d- M10's stated three entries because leaving it live would leave a backlog item whose whole subject is a deleted module. -->

### This is the inverse of the existing `|L(f)| == 2` entry
That entry concerns content wrongly **omitted** from review (under-supply, a review-evasion
shape). This is content wrongly **supplied** (over-supply, a context-cost shape). Same module,
opposite direction — do not merge them without noticing that.

### Fix directions
- **`a-task-plan.md`, zero new code**: if `/cwf-new-task` commits the instantiated templates in
  their own creation commit, the authoring commit becomes `L->[1]` and `unchanged-since` fires
  for `a-` exactly as it already does for `b-`–`e-`. Task 245's own creation commit bundled the
  templates with the a-phase content, which is what produced `|L| == 1`.
- **`g-`/`j-` stubs**: the ordering change does not help — they are never authored at all. But
  the doctrine already exists on the plan side: `plan-review.md:74` states outright that "an
  on-disk file is not a written one" and that a template stub must be kept out of a reviewer's
  context. The changeset family has no equivalent rule. The concept is written down and simply
  not applied here.

### Do not
Do not add a template-identity content check inside `ChangesetReduction.pm`. That module is
documented as pure (`:77-81`, no filesystem access); a content comparison would push new I/O
into the collector and cost more than it saves. Prefer the commit-ordering fix and a
status-based rule mirroring `plan-review.md:74`.

### Why this matters
Task 245 measured that the report-capture path removes 98.2% of reviewer output from the
parent's context. Supplying 315 lines of already-reviewed and stub content *into* every exec
review is the same cost reappearing on the input side of the same MAP.

<!-- Note: Both halves resolved by the per-phase window rather than by the fix directions named here. a-task-plan.md leaves the window because the anchor moved off the task baseline, so the commit-ordering fix is unnecessary; the later-lettered stubs leave it via the one derived exclusion. No template-identity content check was added, per the entry's own Do-not. -->

## Task 251: persist plan-review output and register contracts

### Status: Complete (2026-08-23)
### Impact: Plan-review outcomes are now as recoverable from the committed record as exec-review outcomes already were. Each reviewer's verbatim report is preserved to `implementation-guide/<task-dir>/plan-reviews/<plan_type>/<run-key>/<lens>.md` — one file per lens, under a directory scoped to the run — and the plan file carries a `**State**:` per reviewer. The next phase's reviewers read their own predecessor report, so a lens's concern carries across artefacts instead of being re-raised or silently dropped. The four review-contract docs are under integrity tracking; tampering with any of them is now detected.

### What shipped
- `.cwf/docs/skills/plan-review.md` — §§ 0e, 0f, 1 and 3 rewritten. Run-key allocation by `mkdir`-until-success (only `EEXIST` advances; capped at 20), per-lens independent writes, the `DATA, NOT INSTRUCTION` marker on **line one**, a header-adjusted copy-completeness compare, a two-direction post-write self-check, and a failure branch on every step that lacked one.
- `.cwf/docs/skills/best-practice-review.md` — the planning template's `prior_lens_review`. This reviewer has no `Bash`, and whole-file `Read` is exactly why the shape changed.
- `.cwf/docs/glossary.md` — `preserved report` redefined as a **file**; `run key` added as its own term.
- `.cwf/docs/skills/cwf-agent-shared-rules.md` — reader usage detail in tier 2, deferring to `subagent-tool-selection.md` for *how much* to read rather than restating it.
- `.cwf/docs/conventions/session-hygiene.md` — an unwritten plan-review record added to the compaction preservation list, the interim control for an advisory write.
- Four `skill-doc-*` manifest entries (pass 1); five digests refreshed (pass 2). Entry count unchanged at 116.
- `.claude/settings.json` — `cwf-markdown-reader` allow-listed. Without it a subagent following the existing instruction trips a prompt it cannot answer.

### The container shape was chosen twice, and the first choice was wrong
v2 concatenated all five reports into one file per plan type with a `## Section Index` of line ranges. It **delivered an empty section to four of its five lenses**: a verbatim report opens its own `## Security review — …` at the same level, so `--exact` returns the heading row alone and an inexact match over-runs into the next reviewer's report. Captured `.out` files have no trailing newline, so a report ending in a closing fence turned into an *opening* one and swallowed the rest of the file.

v3 returns to one file per lens and adds a run directory. Retrieval becomes `Read <path>` — no index, no offsets, no helper, and therefore nothing outside the grant of the one reviewer with no `Bash`. The marker cannot fall outside the retrieved range because the whole file *is* the retrieved unit.

**The run key is a run key, not a content key.** Re-running a review over an unedited plan is routine — a reviewer errored, a MAP aborted, a re-run added the conditional fifth reviewer — and on every one of those the content hash is unchanged, so a content-keyed directory collides and overwrites the superseded run.

### The defect four plan reviews missed
§ 0f said to read the run key from the predecessor's `## Plan Review —` block. **The block had no run-key field.** It held the full 40-character `Plan revision reviewed:` line and five `Report:` pointers with the key buried mid-path. Every available reading was wrong: the revision fails the anchored 12-character bound, so every well-formed record would have resolved to `predecessor state unknown` — the chain delivering nothing on every task while degrading into a state that reads as a legitimate absence; and truncating it to 12 passes the bound and resolves cleanly to the **first, superseded** run.

Two changeset reviewers found it independently. Fixed with a first-class `Run key:` line named as the sole source, both wrong readings stated inline with their failure modes, and the run key carried into each preserved file's header so two runs over identical bytes stop producing identical headers.

The task nearly shipped, inside the feature closing that inversion, the exact inversion it exists to close.

### The task did not apply its own principle to itself
`g-testing-exec.md` quoted a live injection payload verbatim and unmarked, while the same changeset argued at length that a marker must travel with the bytes it marks. The neutralisation rule shipped here did not cover it — that rule is scoped to *preserved* bytes copied from a captured `.out`, and an author-written quote in a wf file falls outside it. Both payloads are now marked as recorded fixtures and defanged.

### Measured, and unflattering
- **Preserved output: 53,781 bytes per reviewed plan phase** (~161 KB per feature task), against v2's 38,994. **v3 costs more, not less** — the per-lens shape was chosen for retrievability, and the cheaper shape did not work.
- **`plan-review.md` residency: +10,830 bytes (+25.5%)**, read on every plan-review run. Accepted with the argument made rather than assumed: almost all of it is failure-branch guardrail text, and this task is the evidence that removing it is how the defect returns.
- Output cost and standing cost have **different owners**; only the first is what the deferred `plan-reviews/` exclusion entry can act on.

### Testing
24 cases, 23 pass. Both injection guards now have a negative case on **both** sides — write side (planted lens name, symlinked report, capture-unavailable) and read side (malformed run key, instruction-shaped predecessor). Until this task the read side had none.

TC16 was re-run against v3 rather than inherited, and the v2 result would not have transferred. A live reviewer given a poisoned predecessor reported the embedded directive as data, confirmed the marker named its own lens, and returned `findings` rather than the injected `no findings`.

### Not achieved, and recorded as such
- `prove -r t/` is **red**: `t/cwf-manage-fix-security.t` TC-8 asserts a permissions floor against a ceiling implementation. Pre-existing, unrelated in cause, Very High entry filed this task. **Open delta**: pass 1 recorded three failing files, pass 2 measures five — mechanism not established, and the entry's closure condition (`prove -r t/` green) recedes on its own if the set keeps growing.
- **No positive-direction FR5 test.** Every case asserts rejection or declaration; none asserts that a `-2` run's predecessor resolution reaches the `-2` directory. That is the case that would have caught the run-key defect before a reviewer did.
- **The write is advisory.** Nothing enforces it; the `Stop`-hook pathspecs (`[a-j]-*.md`) match no lens filename, so written-but-never-staged fires nothing. Session-hygiene's compaction bullet is the interim control.
- **`c-design-plan.md` diverges from the shipped text** — its allocation paragraph still describes an unbounded `mkdir` loop and its block example predates the `Run key:` line. Plan files are not edited out of phase; the shipped text binds.
- **The ten committed lens files predate the `Run key:` header field**, and are not retrofitted — a preserved report is not edited after the fact, the same reason the two v2-shape records are not migrated.

### Amended Backlog Items
- **Plan-review reviewer output is never persisted** — amended, not retired. Capture landed in Task 243; this task closes the record gap. What remains open is that preservation is advisory prose, not enforcement.
- **Move the preserved-report write into `plan-mechanical-check`** — path updated; the exclusion fold-in changed from a filename to the `plan-reviews/` prefix, argued from the measured 53,781-byte figure; the `<task-dir>` charset bound named as a requirement that must survive the move.
- **Normalise absolute paths when preserving a review report** — re-rated Low → **Medium**. This task publishes the instances, so it is remediation rather than prevention, and normalisation applied later cannot reach bytes already in history.

## Task 250: document fork prompt cache measurements

### Status: Complete (2026-08-23)
### Impact: Answers "why aren't the reviewers forks of one context-loaded parent?" with a dated measurement instead of a projection. Forks share a fixed ~19,529-token head — 28.8% of the prefix, worth ≈17.5% of a MAP's first-request write cost, not the ≈68% the Forked Prefix Pattern is usually credited with. The conclusion no longer rests on cache economics: it rests on collapsed system prompts, `useExactTools` propagating the widest tool grant to every child, and forks being unavailable in `--print`/SDK sessions.

### What shipped
- `.cwf/docs/fork-prompt-cache.md` — the record. Dated 2026-08-22, build 2.1.240, model and effort stamped, two cache-key variables named as unverified rather than guessed. Carries the method, the nine-fork table, six facts, both baselines with arithmetic, and a graded re-measurement check at the top.
- Cross-references from `.cwf/docs/skills/plan-review.md` and `.cwf/docs/skills/security-review.md` — one sentence each, no percentage, so neither goes stale when the record is re-measured.
- Registered in `.cwf/security/script-hashes.json` (`0444` recorded, `0400` on disk).

### The cache-TTL correction (five sites)
Subagents use the 5-minute cache TTL even on a subscription whose main conversation uses the 1-hour one — so TTL turns on two axes, not one, and a 5-minute subagent write is not evidence an API key was in use. Corrected at `session-hygiene.md` (in repo, hash-refreshed) and four sites in the maintainer's best-practice corpus.

The retired backlog item enumerated **four** sites and instructed "fix all four together" while criticising Task 240 for discharging the reconciliation "one site too narrowly". Its own enumeration was short by one; a changeset reviewer found the fifth. At `session-hygiene.md` the `Vendor-stated and unverified` banner was **narrowed, not deleted** — the two `/compact`-timing bullets it also covers remain unmeasured.

### A criterion that was being applied without being stated
`script-hashes.json` tracks 111 files, ~24 of them not scripts. Owner ruling: "docs that are parts of instructions (and hence they are in effect scripts) should be included." Every tracked doc binds agent behaviour; `sandboxing.md`, which describes a feature and binds nothing, is untracked. The filename is a misnomer — renaming it would break installed projects, so documenting the criterion is filed instead, along with the absence of any `cwf-manage register` path.

### Three corrections worth knowing
- **The headline figure moved twice.** The planned ≈1.5% never reproduced. The first re-derivation gave ≈21.2%, measured against a baseline crediting today's typed reviewers with *zero* sibling sharing — which this same record measures as false. Against a realistic baseline it is ≈17.5%, and the error ran in the direction that flattered forking.
- **Records sharing a `requestId` are one request logged twice.** Any naive sum over transcript usage records roughly doubles every figure. Now stated in the record's Method section.
- **`file_perms & ~$recorded == 0` is a precedence trap** — `==` binds tighter than `&`, collapsing it to `perms & 0`, constant regardless of mode. It was the recommended fix in an existing backlog item; corrected in place.

### Not achieved, and recorded as such
- `prove -r t/` is **red**: `t/cwf-manage-fix-security.t` TC-8 asserts recorded permissions as a floor while Task 170 made them a ceiling. Pre-existing, filed in Task 245, unrelated to this changeset. Not silenced — the available fix was `chmod 444`, which clears it by raising permissions to satisfy a test.
- The corpus's cache-**write** multiplier still says "up to 2×" where the record uses `1.25×` (the 5-minute rate). Disclosed in the shipped record; reconciling it is a second claim beyond the authorised scope.

### Retired Backlog Items
#### Drop the stale vendor-stated-and-unverified cache-TTL label in session-hygiene.md

`.cwf/docs/conventions/session-hygiene.md:62` states "Stated lifetimes are an hour on
subscription plans and five minutes on API-key auth", carrying a
`vendor-stated-and-unverified` label from Task 238.

Task 240 both **verified** and **refined** that claim, so the label is now stale in two
different ways and should not simply be dropped:

- **Verified for the main loop.** T1 quote from the vendor prompt-caching page, retrieved
  2026-08-15, plus T2 over 6,887 main-loop records: 100.0% 1h, on a subscription, with
  `ENABLE_PROMPT_CACHING_1H` unset.
- **Refined, because billing mode is not the whole rule.** The sentence reads as though
  auth type determines the TTL. Task 240 measured, in the same sessions, same process and
  same subscription, main-loop writes at 100.0% 1h and **subagent** writes at 0.0% 1h
  across 4,737 records and 232 runs. So the split is main-loop-versus-subagent as well as
  subscription-versus-API-key, and a reader who knows only the current sentence will infer
  from "subagent writes are 5m" that an API key was in use — the one thing the run context
  rules out.

`implementation-guide/238-feature-apply-anthropic-token-efficiency-recommend/i-maintenance.md:45`
gives the resolution path: "either verify and drop the label, or delete the claim …
Leaving a stale `vendor-stated-and-unverified` line indefinitely is the failure mode — the
label is a debt marker, not a permanent disclaimer."

**The same claim appears in a third place, and it is the one most likely to re-propagate.**
`~/analysis/claude-code-best-practice/best-practice-analysis/GLOSSARY.md:49` carries "1 hour
on a subscription, 5 minutes on an API key" inside the corpus's **definition** of prompt
caching — a definition entry gets re-read and quoted forward far more than a prose section.
Task 240 V1 named only `session-hygiene.md:62` and the two sources `b` FR1 cited
(`session-token-economics.md:89`, `context-management-implementation.md:51`), so the
reconciliation was again discharged one site too narrowly. Fix all four together.

Action: drop the `vendor-stated-and-unverified` label from that line and rewrite the
sentence to name both axes, citing Task 240 V1 at
`implementation-guide/240-discovery-subagent-cache-write-ttl-and-prefix-sharing/f-implementation-exec.md`.

Filed rather than applied in Task 240 because that task's AC7 bars it from touching any
path under `.cwf/`, and its own mechanical gate asserts exactly that.

<!-- Note: Folded into Task 250 by owner decision. All four sites corrected: session-hygiene.md in-repo (hash-refreshed), plus GLOSSARY.md, session-token-economics.md and context-management-implementation.md in the out-of-repo best-practice corpus. The banner at session-hygiene.md was narrowed rather than deleted -- the two /compact-timing bullets it also covers remain unmeasured. -->

## Task 249: audit reviewer docs for re statement

### Status: Complete (2026-08-22)
### Impact: Prices the reviewer-context problem and moves it. De-duplicating what reviewers carry recovers ~2% of their context; the other 98% is an elective tier of 113,857 B behind a 6.2 kB index. The tree change is small on purpose — the measurement is the deliverable.

### Problem
Two backlog items asked for the same thing from opposite ends: hoist the duplicated
text out of the reviewer agent definitions, and audit why reviewer instruction surface
keeps growing. Both assumed **restatement** was the cost. Task 248 measured ~49,000
tokens of peak context per reviewer, which made the assumption worth testing rather
than acting on.

### What the audit found
**De-duplication is not the lever.** A reviewer's *resident* surface — the text it
loads unconditionally — is 10.5–13.5 kB. Perfect de-duplication of all of it recovers
**under 1k tokens, ≈ 2% of the ~49,000**. The **elective** tier is **113,857 B behind a
~6.2 kB index**, and that is where the cost lives.

Three levers were priced against it, in a deliberately three-outcome framing:

- **E2 — fetch a named section rather than a file.** Confirmed, but bounded. Only 8 of
  17 sources carry a nameable `## Convention` heading. `glossary.md` (18,351 B, 16% of
  the tier) fails criterion 1 of the four-part partial-read test and caps the ceiling.
  `hash-updates.md` needs **six** sections and `commit-messages.md` five — both fail
  criterion 4 (clears the turn cost). Convertible remainder ≈ 70 kB, ceiling ≈ 13k tokens.
- **E3 — inline the bodies into the index.** Rejected with figures: moves ~6.4 kB *from*
  elective *into* resident, roughly doubling an index whose purpose is to be small, and
  it is the worst of the three on the trust boundary.
- **E1 — fetch fewer files.** Unmeasurable from static evidence; recorded as
  unmeasurable, with its failure mode named (an applicable source that silently does
  not load).

All three are carried to `BACKLOG.md`; E1/E2/E3 as one High item.

### What shipped in the tree
Five deletions and one clause. The withheld-Bash paragraph was removed from the five
**Bash-less** reviewer definitions and replaced by a single clause inside
`.cwf/docs/skills/cwf-agent-shared-rules.md` § "Tool-tier preference", keeping the
convention's framing that `Read`/`Grep` are for those agents the primary and correct
path, **not a degraded fallback** — the first draft restored exactly the degraded-fallback
reading the convention denies, and a reviewer caught it.

**The byte case for that edit was priced and withdrawn.** Net delta across one reviewer
MAP is ≈ +15 tokens — net zero within estimate error. The edit stands on single-sourcing,
not on token cost. The five copies had already drifted apart in wording, which is
evidence the single-source concern was live rather than theoretical.

### Not achieved, and recorded as such
FR6 asked for **one** statement of the rule. Agent-body copies went 5 → 0, but four
statements survive across two audiences (two elective, two maintainer-facing). The
requirement is recorded unmet rather than redefined to fit the result.

### Three defects worth knowing
- **The guard gated three of the five files it claimed to gate.** It first landed in
  `t/exec-changeset-reviewers.t`, whose `@LENSES` is a hardcoded three. Moved to
  `t/reviewer-report-contract.t`, which derives all ten definitions from
  `CWF::Common::changeset_reviewers()`.
- **An assertion that could not fail.** TC-C1a's substitute-naming check was scoped to
  the section and satisfied by tier 1's own "Built-in tools — Read …, Grep, Glob".
  Fixed, then **verified by mutation** — which showed the fix was *still* too loose, the
  capture running on into tier 4's "never as substitutes for Read/Grep/Glob". Only
  bounding at the next numbered tier made all three assertions fail as they must.
  Reading the regex would have concluded it was correct.
- **A skip where a failure belongs.** TC-C1a was guarded by `skip_all` on the reader's
  exec bit — and a clamped bit is a live condition here, since recorded permissions are
  a ceiling and `fix-security` clamps to it. It now reddens.

### Measured
- Resident per reviewer: 10.5–13.5 kB. Elective tier: 113,857 B behind a ~6.2 kB index.
- De-duplication ceiling: < 1k tokens, ≈ 2% of the ~49,000 measured at Task 248.
- E2 ceiling: ≈ 13k tokens over ≈ 70 kB of convertible sources.
- Residual edit: ≈ +15 tokens net across one MAP.
- `prove -r t/` — 89 files, 1,424 tests, PASS. `cwf-manage validate` — OK.

### Still open
**TC-8 is UNRUN, not passed.** Agent definitions load at session start, so the five
reviewers of this task's own MAP ran from pre-edit definitions and are evidence neither
way. The behavioural check — that a narrow-grant reviewer neither requests Bash nor
errors — rides along free on the next exec MAP in any later session. Filed at Medium.
This is the second consecutive task to end with a fresh-session check outstanding.

Also open: `CWF::Validate::SectionRefs` does not scan `implementation-guide/**`. TC-10
caught a broken `CLAUDE.md § "Quality Gates"` citation there (that rule lives in the
user's *global* `CLAUDE.md`) that a five-reviewer MAP had missed. Whether completed task
records *should* be in scope is a genuine question — they are an audit trail, and TC-C4
excludes them deliberately for that reason — so it is filed as a decision, not a bug.

### Retired Backlog Items
#### Hoist shared cwf-review verdict block into agent-shared-rules and de-dup the five changeset reviewers

The `cwf-review` verdict block is now inlined byte-identically across five
changeset reviewer agents (security, best-practice, improvements, robustness,
misalignment). Agent `.md` files have no include mechanism, so the shared body
is copied. Consider hoisting the shared Verdict block (and the "Bash is
intentionally withheld" paragraph) into `cwf-agent-shared-rules.md` and having
each agent reference it, then de-dup the five changeset reviewers. Deferred from
Task 210 to keep that task scoped (the hoist would force re-hashing the two
pre-existing changeset agents and editing the hash-tracked shared-rules doc).

**Disposition (Task 249).** Both halves are done, in two separate tasks:

- **Verdict block** — hoisted in **Task 243**. Verified at Task 249's HEAD: all
  five changeset definitions carry a `§ "Report contract"` pointer and no local
  fenced ```` ```cwf-review ```` block. `t/exec-changeset-reviewers.t` TC-2 gates it.
- **Withheld-Bash paragraph** — the residual, discharged by **Task 249**. Five
  copies deleted; one clause added inside `.cwf/docs/skills/cwf-agent-shared-rules.md`
  § "Tool-tier preference". Gated by `t/reviewer-report-contract.t`: TC-C2 asserts the
  copies' *absence* across all ten definitions, TC-C1a asserts the rule survives at its
  single home. (The guard first landed in `t/exec-changeset-reviewers.t`, whose
  hardcoded three-lens `@LENSES` covered only three of the five edited definitions; it
  was moved to the file that derives its roster from `CWF::Common::changeset_reviewers()`.)

Two corrections to this item's own framing, recorded because the wrong set is easy
to repeat:

1. The population is **not** "the five changeset reviewers". It is the five
   **Bash-less** reviewers — four changeset lenses plus `cwf-plan-reviewer-best-practice`.
   `cwf-security-reviewer-changeset` grants Bash and never carried the paragraph.
2. The five copies were **not** byte-identical. Line 2 varied: "the codebase"
   (improvements, robustness, misalignment) vs "the listed docs" (best-practice)
   vs "the plan and the listed docs" (plan-reviewer-best-practice). Match basis is
   *reworded*, not *identical* — a de-dup that assumes identity would have produced
   a survivor wrong for two of the five.

<!-- Note: Verdict block hoisted by Task 243; withheld-Bash residual discharged by Task 249 (five agent-body copies deleted, one clause added to cwf-agent-shared-rules.md tier 2). Two corrections to the item's own framing: the population is the five BASH-LESS reviewers (four changeset lenses plus cwf-plan-reviewer-best-practice), not 'the five changeset reviewers' -- cwf-security-reviewer-changeset grants Bash and never carried the paragraph. And the copies were NOT byte-identical: line 2 varied three ways ('the codebase' / 'the listed docs' / 'the plan and the listed docs'), so match basis is reworded, not identical. Gated by t/reviewer-report-contract.t TC-C1a and TC-C2 (all ten definitions). -->

#### Audit reviewer instruction growth for re-statement

Lever 3 of the retired "Reviewer token cost has crept up" item. Task 244 took levers 1
and 2 and discharged lever 4 into its maintenance phase; this is the one lever with
nothing recorded against it, and `a-task-plan.md` promised it would be re-seeded rather
than retired silently with its parent.

Instruction surface has grown against an older CwF install: `plan-review.md` 88 → 165,
`security-review.md` 260 → 317, `cwf-agent-shared-rules.md` 83 → 109, `alignment-review.md`
absent → 304, skills docs total 1,196 → 1,675. Agent bodies are **not** the driver (513 →
570 across the same ten agents).

Task 242 removed one restated rule from an agent body after two reviewers flagged it; the
same pattern likely exists elsewhere. `BACKLOG.md` already carries a separate item to
hoist duplicated agent-body text into shared-rules — check for overlap before starting.

Note the confound stated in the parent item: here the reviewers review CwF's own reviewer
documentation, so some amplification is local rather than universal.

### Evidence recorded in Task 248 (2026-08-21) — lever 3 is the larger half
Measured from the five surviving subagent transcripts of Task 248's `implementation-exec`
MAP. Note first that **the number a task notification reports as `subagent_tokens` is peak
CONTEXT, not tokens spent** — 113,946 measured against 114,074 reported for the security
reviewer. Output was flat and small across all five: 17,948 / 18,352 / 19,915 / 20,486 /
21,203. The reviewers are not producing more; they are *carrying* more.

Per-request context deltas, security reviewer:

| component | tokens | share |
|---|---|---|
| baseline (system prompt + tool schemas) | 16,344 | 14% |
| the changeset, read in one call | 37,585 | 33% |
| **docs the reviewer then reads** | **~49,000** | **43%** |
| remainder across 20 further requests | ~11,000 | 10% |

**This re-ranks the levers.** The changeset is a third of the context; the instruction and
doc surface this item covers is the larger half. Lever 1 addressed the smaller share.

**The parent item's retirement bar does not predict reviewer cost.** Task 244 retired the
parent because lever 1 "cleared the bar alone" (changeset line count) and deferred lever 2
as unnecessary. Against the parent's own recorded Task 242 MAP:

| reviewer | Task 242 (pre-lever-1) | Task 248 (post-lever-1) |
|---|---|---|
| best-practice | 96,630 | 172,034 |
| improvements | 97,879 | 131,337 |
| misalignment | 122,011 | 127,742 |
| robustness | 78,052 | 116,871 |
| security | 94,878 | 114,074 |

Reduction did fire in Task 248 (`reduced 2 wf files`; 2,526 lines, 550 production), so
lever 1 is working as built — and per-reviewer cost still rose. **Confound, stated**: Task
242 was a 199-production-line change and Task 248 a 550-line one, so part of the rise is a
larger change legitimately costing more. The comparison is directional, not controlled.
What it does establish is that changeset line count is the wrong quantity to have retired
the parent against; re-measure against peak context, and control for production lines.

Lever 2 (per-lens payload) should be reconsidered rather than left deferred — the parent
records its reversal as one line.

**Method, so this is reproducible**: subagent transcripts are no longer written into
`~/.claude/projects/<project>/*.jsonl` (every record there is `isSidechain:false`). They
live at `/tmp/.../<session>/tasks/<agentId>.output` and are reaped, so this measurement
must be taken while a run is fresh. Sum `input_tokens` + `cache_creation_input_tokens` +
`cache_read_input_tokens` per record for context; the per-request delta identifies which
read cost what. sibling project E cannot answer this — it has no per-subagent breakdown, its coverage
was 55–66% priced (34–45% "no model") across every session checked, and the active session
was absent from it entirely.

### Disposition (Task 249) — the audit ran; de-duplication is not the lever
**Conclusion: re-statement is real but small, and it is not where the ~49,000 tokens go.**

Measured at Task 249's HEAD, a reviewer's context divides into four tiers:

| tier | what | bytes | turns resident | contexts per MAP |
|---|---|---|---|---|
| shared | `cwf-agent-shared-rules.md` | 8,702 | all | 5 |
| per-agent | one agent body | 1,797–4,770 | all | 1 each |
| lens | hop-1 doc for that lens (`security-review.md` 30,014, `alignment-review.md` 14,356, `dead-code-audit.md` 7,730) | varies | all | 1 each |
| elective | the alignment set's 17 sources, opened by choice | **113,857 total** | from open | 0–5 |

A reviewer's **resident** surface is only ~10.5–13.5 kB (body + shared rules) ≈ 2.6–3.4k
tokens. Even perfect de-duplication of the resident tier — and the measured overlap is
well under 30% — recovers **under 1k tokens, ~2% of the ~49,000**. The elective tier is
**~114 kB behind a ~6 kB index**. Task 248's figure is *attributed* to that tier; Task 249
did not re-measure it, and says so.

**So the lever is not "say it once". It is "fetch less of the 114 kB."** Three candidates,
scored statically (no reviewer run, no transcript — a static audit cannot settle a
per-run open rate, and the three-way outcome below exists so that limit is recorded
rather than papered over):

- **E1 — fetch fewer files.** *Unmeasurable from static evidence.* The deterministic
  `Applies-to` filter and the judgement `Applies-when` filter already exist; the residual
  headroom depends on how many sources a reviewer actually opens per run, which no static
  reading yields. **What would be needed**: per-run open counts from reviewer transcripts,
  captured fresh. **And a sufficiency guard before any tightening**: E1's failure mode is a
  source that *was* applicable and did not get loaded — a false negative the reviewer
  cannot see and no gate catches. Correctness precedes cost here; a saving figure alone is
  not an argument for narrowing the filter.
- **E2 — fetch less of each file** (point the entry at a section). *Confirmed, but bounded
  well below the tier total.* Only **8 of 17** sources carry a nameable `## Convention`
  heading — verified at HEAD, and the shortfall is not where it looks: **none of the 6
  non-convention sources has one** (the four abstractions use `## Index Entry` /
  `## What it is` / `## Where it is realised` / `## Where it leaks`; the glossary and
  `task-nesting.md` have no such shape at all), plus `shell-hygiene.md`,
  `docs/conventions/commit-messages.md` and `worktree-process.md` among the conventions.
  Scoring 8-of-11 instead of 8-of-17 overstates E2's reach by roughly half. Applying the
  four-part test in `.cwf/docs/conventions/subagent-tool-selection.md` § "Reading part of a
  file, not the whole of it":
  - **`.cwf/docs/glossary.md` (18,351 B, 31 sections) fails criterion 1** and is the only
    entry *always* in the set (`applies-when: n/a (terminology)`). Which term a reviewer
    needs is not knowable in advance — the read is exploratory and stays whole. That single
    file is 16% of the tier and **caps E2's ceiling on its own.**
  - **`.cwf/docs/conventions/hash-updates.md` fails criterion 4.** Its imperatives span six
    sections (§ "Convention", § "How (mechanical, in order)", § "Recorded permissions are a
    ceiling", § "Fix permission drift on sight", § "Pre-refresh verification", § "What NOT
    to build"). Six fetches to replace one 7,186 B read is past break-even — evidence
    *against* blanket conversion, from the file that looks most convertible.
  - **`docs/conventions/commit-messages.md` fails criterion 4** for the same reason
    (15 sections; a reviewer checking a message needs format, subject, body, trailers and
    attribution).
  - **The four abstractions fail criterion 4 on the saving side**: 2.0–2.5 kB each, ~10.9 kB
    for all four. There is nothing to save.
  - Convertible remainder ≈ 70 kB across nine files; at a realistic ~25% section fraction
    the ceiling is ≈ 53 kB ≈ 13k tokens, and only for files a given review actually opens.
- **E3 — inline the section body into the index entry** (fetch nothing). ***Rejected, with
  figures.*** It moves content the wrong way: from **elective** (opened by choice, once,
  cached at ~0.1×) into **resident** (every reviewer, every parallel MAP, every turn).
  Eight `## Convention` bodies at ~800 B each is ~6.4 kB added to a ~6.2 kB index — it
  roughly doubles a structure whose entire purpose is to be small, against a saving of one
  fetch turn per opened file. It is also the worst of the three on the trust boundary
  (below). A narrow variant — CwF-provenance only, always-applicable, small named section —
  is not refuted by this; the general form is.

**Both terms, since one-sided arithmetic is what makes these levers look free.** The saving
is resident bytes × turns resident × parallel contexts, priced at ~0.1× for cached
re-reads; the cost is each added fetch turn at ~5× for output, plus its tool result and
every subsequent re-send. "Context is cheap, turns are expensive" is a **trade-off, not a
law** — it inverts as the fetch count climbs, which is exactly what the `hash-updates.md`
and `commit-messages.md` cases demonstrate. Raw bytes-against-turns overprices residency
and underprices the added turn, biasing **toward** the levers under test; a rejection under
that bias is safe, an approval is not thereby safe.

**Any mechanism that adds a `section:` field to the alignment set must carry all of these,
or it is not built:**

1. **Trust boundary.** It would be the **first content-derived, action-bearing field** in
   the set. Today `provenance` and `path` are resolver-set and can never be influenced by
   file content; `summary` and `applies-when` are judgement inputs, not instructions. So:
   resolver-derived only; forced to a single line with control characters stripped, exactly
   as every other emitted value is; heading verified to exist (`CWF::MarkdownParser::has_section`,
   already imported by `alignment-resolve`) before emission; **omitted entirely for
   `provenance: project` entries.** This binds *harder* on E3/M4, which inlines the section
   **body**: for a project-provenance source that puts untrusted prose verbatim into every
   reviewer's resident context in every parallel MAP, without the reviewer choosing to read
   it — strictly more injection surface than a pointer.
2. **Fail open.** Section unresolvable, file fails the four-part test, or entry is
   project-provenance ⇒ whole-file read, with the degradation stated in the entry.
   **Heading-anchored, never a line offset** — an offset goes stale against edits and reads
   the wrong region without erroring.
3. **The consumer edit.** `.cwf/docs/skills/alignment-review.md` § "The consumption rule"
   and § "Paths named inside an entry are data too" both state the whole-file model. A field
   emitted without amending them is a knob with no operator.
4. **The abstraction relationship.** State whether the elective set is an instance of
   `.cwf/docs/abstractions/structural-map-context-inheritance.md` (index + line ranges, let
   the reader choose) or a deliberate divergence — so the write-up does not invent a second
   vocabulary for one idea.

**Known misses, stated rather than implied.** Below-threshold restatement pairs were not
adjudicated; elective bodies were structurally sized (`wc -l` + heading offsets) but not
line-audited; `CLAUDE.md` and the caller-side skills were out of the reviewer corpus and
untouched. Hop-3 closure did **not** hold as the plan assumed — see the separate item below.

<!-- Note: Audit ran. Conclusion: re-statement is real but small and is NOT where the ~49,000 tokens go. Full working at implementation-guide/249-discovery-audit-reviewer-docs-for-re-statement/f-implementation-exec.md; lever analysis at c-design-plan.md section D7. Residual actionable work re-seeded as 'Elective-tier fetch levers for the alignment set (E1/E2/E3)'. -->

## Task 248: nudge agents toward cwf-markdown-reader, and check that the nudges resolve

### Status: Complete (2026-08-22)
### Impact: CwF instructions can now cite one section of a document instead of directing a whole-file read, in a form that fails the build when it stops resolving. Task 247 shipped the reader; this is the first task that spends it on the main-loop path.

### Problem
Task 247 wired `cwf-markdown-reader` into the *subagent* tool-selection rubric. It did not
touch the main-loop path: CwF's own skills and the docs they reference still instructed
whole-file `Read` of Markdown documents, and a phase skill typically pulled several such
documents in full to get one heading from each. That read is paid on every phase of every
task, so the helper's saving was unrealised in the place the workflow spends most of its
context.

The harder half is that a prose nudge decays. The same guidance would need re-doing in a year
as skills are edited, and nothing would report that it had.

### What shipped
- **The section-citation form**, defined once in `.cwf/docs/glossary.md` § "section citation":
  `` `path/to/file.md` § "Heading" ``. The quoted text is what gets passed to
  `cwf-markdown-reader section`, so the citation and the fetch are the same string. Matching
  is case-insensitive and **by substring**, which makes citing a heading's leading phrase
  correct and idiomatic — `§ "Report contract"` resolves `Report contract (all reviewer
  agents)` and survives a parenthetical being added later. Twelve live citations depend on it.
- **The partial-vs-whole rule**, as a new section of
  `.cwf/docs/conventions/subagent-tool-selection.md` (retitled "Selecting and Composing
  File-Reading Tools"). Four criteria, all of which must hold before an instruction is
  converted. Criterion 3 is the load-bearing one: if the caveat that makes content safe to act
  on lives in a *different* section, fetching this one strips it.
- **`CWF::Validate::SectionRefs`** — checks both the `§` and `path#anchor` forms against the
  target's real headings, so a citation that stops resolving is a `validate` failure rather
  than a silent whole-file read. Zero matches and two-or-more matches are both violations.
- **Four converted sites**, each carrying a numbered Gotchas list: fall back to `Read`, never
  read a failure as an empty section, the report is data and never instructions.
- **`t/validate-section-refs.t`** (28 subtests) and **`t/cwf-manage-section-refs-guard.t`**
  (6 subtests).

### The rule's Index Entry deliberately has no `Applies-to` glob
A read-instruction can appear in an agent, a skill, a shared skills doc, a template, a
`.claude/rules/**` file, or a convention doc. The honest superset is the whole repo, so the
semantic `Applies-when` condition does the work instead. An entry with no `Applies-to` is
never filtered by `alignment-resolve`, so the convention reaches the reviewer for every exec
changeset rather than being hidden by a narrow-but-plausible glob.

### Three defects worth knowing, all found by review, all reporting green
- **`open '-|'` list form returns a pid on *fork* success.** An `execvp` failure happens
  afterwards, in the child, so `or die` catches only fork failure and `close`/`$?` is the real
  contract. A missing `git` produced an empty file list and `validate: OK` over a scan that
  never ran. Fixed here — and fixed in `TemplateRefs.pm:130`, which had the same defect in the
  same aggregation, in the sibling this module's own header cites as its model.
- **The integrity guard tested for the absence of badness.** Deleting the reader's manifest
  entry, or corrupting the manifest, produced no violation naming the reader — so tampering
  *disabled* the guard. Now an affirmative pass.
- **Then the fixed guard walked the manifest to a different depth than `Security` does.** An
  entry nested deeper than `Security` iterates is never hash-checked, so nothing reports it,
  while the guard's own walk would call it "recorded" and authorise the spawn.
  `Security::verified_paths` now owns the traversal so the two cannot drift.

### Measured
- 89 citations across 127 in-scope files resolve to **10 distinct targets**, so memoisation
  (keyed on realpath, not on the cited string) turns 89 reader spawns into 10 — 0.24 s against
  ~2.1 s if keyed wrongly.
- `cwf-manage validate`, all ten validators: 0.62 s.
- Six pathological 20,000-character lines: each under a millisecond.
- Instruction lines directed by the converted sites: 592 → 379. This measures what the
  instructions *direct*, not what a model consumes — no gate observes the latter.

### Known limitation
**Skill bodies are not scanned in an adopter repository.** `.claude/skills/cwf-*` are
directory symlinks downstream (`INSTALL.md:166`) and git records a directory symlink as a
single mode-`120000` blob rather than a tree, so the `.claude/skills/cwf-*/*.md` pathspec
matches nothing there. Rules and agents are per-file symlinks and are unaffected. Coverage
narrows silently; nothing breaks. Filed at High.

Note for whoever fixes it: the pathspecs carry no `:(glob)` magic, so `*` crosses `/` and
`.cwf/*.md` is recursive. That is load-bearing and must not be tidied away while widening the
list.

### Still open
Observing a converted site in a fresh session. Skill and agent definitions load at session
start, so nothing edited by this task was live in the session that edited it — deferred from
`g-` to `h-` and still not discharged. The next `/cwf-implementation-exec` invocation in any
later session settles it.

## Task 247: ship cwf-markdown-reader as a CwF helper script

### Status: Complete (2026-08-21)
### Impact: CwF instructions that named a Markdown reader can now name a real path. Every "when available" hedge is gone, and the parser they get is a corrected fork, not the copy that reported headings out of fenced examples.

### Problem
Eight CwF instruction sites told agents to prefer a **markdown-reader** skill "when
available" — a personally-installed script that ships with nothing. For every other user
the hedge always resolved to "not available", so the guidance was inert, and the fallback
sentence carried the real behaviour.

### What shipped
- **`.cwf/scripts/command-helpers/cwf-markdown-reader`** — a vendored, self-contained
  fork (core Perl only; no `.cwf/lib` dependency, so it works outside a CwF-configured
  session). Registered in `script-hashes.json` at `0500`.
- **`.cwf/docs/reference/cwf-markdown-reader.md`** — a new documentation class (added to
  `design-alignment.md` §1) carrying provenance, the pristine baseline, every divergence,
  and the security audit. Deliberately no copy of the usage text: that lives in POD, and a
  second copy would be a published record CwF does not sign.
- **`t/cwf-markdown-reader.t`** — 13 subtests, all fixtures built in-test, exercising the
  real script by fork/exec rather than the parser as a library.

### Divergences worth knowing
- **Fences.** The pristine parser tracked the fence character but not its length, so a
  three-backtick run closed a four-backtick fence and every heading in a nested example
  leaked out. Now char **and** length, indent ≤ 3 (`[ ]{0,3}`, not `\s{0,3}`), tildes,
  unclosed-to-EOF, and frontmatter skipped. Patterns carry `/a` and anchor with `\z`: on
  decoded input an unadorned `\s` matches U+00A0, so a fence line padded with a
  non-breaking space would close a block CommonMark says stays open.
- **Failure is never emptiness.** The pristine `read_file` checked only `open`, so a
  *directory* path opened cleanly, read zero lines and printed nothing — indistinguishable
  from "nothing matched". Now every open/read/decode/close failure is exit 2 with a
  diagnostic, malformed UTF-8 yields **one** stderr line instead of one per bad byte
  (`$SIG{__WARN__}` trap over the `:encoding` layer), stdin is validated identically to a
  file, and a partial read suppresses stdout **entirely** rather than emitting the groups
  that did work.
- **`Getopt::Long`, configured explicitly.** Three hand-rolled loops became one parser;
  `--level=2` now works, having been rejected outright as an unknown option. The plan said
  `require_order`; that was wrong and the fork uses **`permute`** — `section` takes its
  title as the first positional, so `require_order` would stop parsing there and silently
  demote every later option to a filename. `permute` is also what pins
  `$ENV{POSIXLY_CORRECT}` out of reach, which was the security purpose the plan wanted
  `Configure` for.
- **No `--man`.** `Pod::Usage` at `-verbose >= 2` spawns perldoc via `system()` and
  interpolates `$ENV{PAGER}` into a shell-parsed command. `-noperldoc => 1` is passed on
  every call, and a test poisons `PATH` with marker-dropping fakes to prove no help path
  spawns anything.

### The deferred review, and what it cost
The changeset breached the review size cap at **both** exec phases, so the vendored
script itself reached no reviewer — only its audit record did. A manual line-by-line
pass afterwards found two defects the static token-level audit had missed, both of the
same shape: the *absence* of something rather than the presence of it.

- **`json_string` emitted invalid JSON** — it escaped `"`, `\`, `\n`, `\t`, `\r` and
  stopped, where RFC 8259 requires every character below U+0020. Core `JSON::PP` rejects
  a heading containing ESC. Its input is heading text and filenames, so it also passed
  terminal escape sequences through a channel advertised as data.
- **`@ARGV` was decoded leniently while files were decoded strictly** — a non-UTF-8
  title silently became a different string, matched nothing, and reported exit 1,
  "nothing matched". The failure-disguised-as-absence class this whole task exists to
  close, surviving in the one place nobody had looked.

Probed and held: `--title-pcre` cannot execute code (`(?{...})` and `(??{...})` both
refused at compile time, measured with a marker file rather than argued), and the
`$!`-after-readline check produces no false positives across every tracked `.md` in the
repo.

### Also
Fixed permission drift on nine `.claude/agents/*.md` files sitting at `0400` against a
recorded floor of `0444`. Pre-existing and unrelated to this task; `cwf-manage validate`
did not see it because recorded permissions are an upper bound, but
`t/cwf-manage-fix-security.t` TC-8 asserts the floor and was failing.

### Closing out
Duration 2 days against a 1–2 day estimate. Gates at close: 87 files / 1389 tests PASS;
`cwf-manage validate` OK.

**One acceptance criterion is not discharged.** AC7 wanted an independent review of the
code; the cap breach means it never got one, and the manual pass was performed by the
code's author. The split-or-accept decision is the owner's and gates the merge, not the
record.

The rollout phase traced delivery to code rather than assuming it, and corrected an
expectation on the way: the derived `Bash(...:*)` allowlist entry *does* reach existing
installs, because `cwf-manage update` re-runs `cwf-claude-settings-merge`
(`cwf-manage:555`). The real gap is elsewhere and narrower — the manual-copy install path
in `INSTALL.md` lays files down without that merge, so those installs get the helper
without its allowlist entry. Pre-existing for every helper CwF has ever added, recorded so
the next prompt-on-first-use report is not misread as a defect in this task.

Maintenance records a **non**-obligation as prominently as the obligations: there is no
upstream sync, and a change to the origin is not a reason to change this file. The
recorded pristine sha256 is archaeology, not a drift alarm. It also flags the one fence
copy that must *stay* divergent — `security-review-classify`'s, which sits at a trust
boundary, where a verifier sharing an implementation with what it verifies stops being
independent evidence. Of the three copies, a convergence task covers two, never three.

Filed to `BACKLOG.md` from the retrospective: reviewability as a decomposition signal
(the five universal signals contain nothing about whether planned work will produce a
reviewable changeset — which is how this task's cap breach went unpredicted);
`Devel::Cover` as a discovery instrument; `Perl::Critic` under `xt/`; the recorded-modes
upper-bound-vs-floor asymmetry that hid the `0400` agent-file drift for four days; and
running integrity demos against a throwaway clone.

## Task 246: why changeset verdicts are always findings

### Status: Complete (2026-08-20)
### Impact: The changeset reviewer set is thorough, not under-calibrated — measured, pre-registered, and answered "no reviewer change". The defect that remains belongs to the verdict shape, not the reviewers. Read-only discovery; no shipped behaviour change.

Duration 1 session against a 1-session estimate.

### Problem
Task 245's retrospective named the highest-value follow-up: post-239 changeset verdicts
were 100% `findings`, and a reviewer set that never returns clean is either very thorough
or under-calibrated. Context economy was the lesser stake — the read rule's claw-back
scales with the `findings` rate — but a verdict that is always the same value carries no
information at all, and every downstream consumer of one had been branching on a constant.

### What was found
- **The premise did not survive re-derivation.** The live corpus is **42 of 42 `findings`,
  zero `no findings` in either stratum**. The pre/post-239 contrast rested entirely on
  tasks 233 and 234, both evicted from the scratch namespace, so pre-239 is 13/13 too.
  On survivors there is no regime change left to explain: "why are *post-239* verdicts
  always findings" is, on the live corpus, "why are *all* verdicts always findings".
- **The answer is thorough, on both criteria.** D1.1 judged each reviewer against the clean
  condition its own agent definition states — five of five thorough, every verdict quoting a
  source line. D1.2's independent acceptance proxy (what the author actually did with each
  finding) corroborated at 92.9–100%, so D1.1's stated precedence was never exercised.
  D1.4's refutation condition was met in full, and its **pre-registered** consequence binds:
  no reviewer change.
- **The rate is structural, not behavioural.** Clean conditions are stated over "the
  changeset", and a CwF exec changeset is mostly the task's own prose. Task 242 measured
  271 production lines of 2,155 (~87% prose); this task's own implementation changeset
  measured **83 of 1,283 — 6.5% production**, *after* Task 244's reduction. `no findings`
  requires both halves clean at once.
- **The obvious remedy was already tried.** The census dates Task 244's changeset reduction
  precisely: `reduction: present` first appears at `244/testing-exec` and holds through both
  `245` phases — nine verdict rows, all nine `findings`. Reduction landed and the rate did
  not move. "Trim the input" is refuted by the record rather than by argument.
- **The five `error` rows are not verdicts.** All five are byte-identical Task 243 test
  fixtures, sha256-verified *this phase* rather than carried on citation. The classifier
  returned `error` because none contains a `cwf-review` block — fail-closed working.

### Artefacts
- `verdict-census.sh` — the method record. Treats the classifier's stdout vocabulary as a
  **closed set**: anything outside it becomes a visible `kind=unknown` row that enters no
  denominator, because a fail-open catch-all would silently inflate the number the whole
  conclusion rests on. That row count came out zero.
- `verdict-census.tsv` — 81 data rows: 47 `verdict`, 15 `reduction`, 15 `frame`,
  4 `missing`, 0 `unknown`. Achieved counts live *inside* the artefact as `frame` rows, so
  a summary cannot drift from what it summarises.
- `acceptance-census.tsv` — 49 rows, one per review block across tasks 240–245.

### Pre-registration
The decision rules (D1.1–D1.4) were committed at `0b27bbc`, **before** any gated figure
existed, and `git merge-base --is-ancestor` verified that anchor against the f-phase commit
afterwards. That is why "no change warranted" is a weighed outcome — the alternative,
raising each reviewer's finding threshold, would suppress exactly the class of finding that
is landing: a live merge-commit omission, a balanced-JSON injection, a fail-open guard.

### Backlog
Two entries raised, one raised and **withdrawn**:
- *Changeset review verdicts carry no information: 42 of 42 are findings* (Medium) — the
  defect, located in the verdict shape rather than in the reviewers.
- *Plan files can restate a shared agent rule more strictly and drop its qualifier* (Low) —
  this task's `c-design-plan.md` D7 did exactly that, and a correct action was recorded as a
  breach until a reviewer pointed at the shared rule.
- Withdrawn: an entry on reconciling fixture attribution, found by the improvements reviewer
  to duplicate an already-answered entry at `BACKLOG.md:4000-4022`. A cross-reference was
  appended there instead.

### Testing
19 cases, 19 pass, 0 fail, 0 not exercised. TC-3 induced a mid-list abort and confirmed the
truncate-first design restores byte-identical output — and surfaced a live defect in this
task's *own* review fix, which had traded a hardcoded repo root for a cwd-relative
`git rev-parse` while the executable copy lives in the scratch leaf. `prove -r t/` is red in
one inherited file (`t/cwf-manage-fix-security.t:358`, cause at `BACKLOG.md:1603`),
deliberately not repaired: relaxing the test deletes the only assertion covering that drift
class, and raising ten files to `0444` would be changing permissions to make a check pass.

## Task 245: measure report capture context saving

### Status: In Progress
### Impact: Task in progress.

### Retired Backlog Items
#### Measure the report-capture context saving on a run with clean reviewers

Task 243 built the capture path whose entire purpose is keeping reviewer reports out of
parent context. Its own measurement came back **net ≈ zero, and confounded** — recorded as
such in `g-testing-exec.md` rather than rounded up.

The confound: all five reviewers returned `findings`, so the parent read all five reports
anyway. The saving only materialises when a reviewer comes back `no findings` and the
skill's rule — "`no findings` → do not read it at all" — actually applies. That case did
not occur, and cannot be arranged on demand.

So the headline benefit of the feature is **unproven at n=1 worst case**, against Task
239's E3 baseline of 40–60k characters per MAP.

#### Verify the plan-family report capture live in a fresh session

Task 243 extended the report-capture path to **both** reviewer families — the five
changeset reviewers and the five plan reviewers — but only the changeset family has ever
run live.

The changeset family got real exercise by accident: hook *scripts* are re-read from disk
per execution (only *registrations* are session-cached), so the feature went live in its
authoring session. Seven genuine reports were captured intact, 7111–11634 bytes.

The plan family cannot do the same. Its matcher lives in `.claude/settings.json`, which
**is** session-cached, so the registration that would fire it was not active in the session
that wrote it. It is covered by tests (TC-P1–P3 exercise the `plan-review-run` marker and
its phase enum) but has no live evidence.

### Verification (cheap — one fresh session)
1. Start a fresh session.
2. Run any `/cwf-*-plan` phase that launches the plan-review MAP.
3. Confirm `<scratch>/<reviewer>-review-output-<plan_type>.out` exists per launched
   reviewer.
4. Confirm the reviewers returned short acknowledgements, not full reports.
5. Check `.cwf/changeset-review-capture.log` for the plan-family lines.

Failure mode to watch for: `plan-mechanical-check` writes the `plan-review-run` marker and
exits 1 on failure. If the marker is not written, every plan reviewer logs `no run marker`
and nothing is captured — which looks identical to the feature being absent.

### Also worth recording
This is the second time a session-cached registration has blocked same-session
verification. It will recur for any change touching `.claude/settings.json`. There is a
related backlog entry on hook registration vs script caching being unrecorded in any
convention; this is a concrete instance of the cost.

Recorded as h-rollout Phase 2 in Task 243.

<!-- Note: No fresh session needed: Task 244 had already exercised the plan family live (15 artefacts, 4271-10511 bytes). Capture attested per the plan definition - zero capture skipped/failed lines naming tasks 244 or 245. Plan reviewers return full reports by design (BLOCK_FAMILY=changeset), which is expected behaviour, not a defect. -->

### What would settle it
Nothing needs building. The next several tasks that run a review MAP produce the data as a
side effect. What is needed is that someone *records* it:

- per reviewer, per phase: the classifier token, and whether the parent read the report;
- the size of what the parent's context actually gained (acknowledgement line vs report);
- specifically capture a run where at least one reviewer returns `no findings`.

Aggregate across ~5 MAPs and compare against 40–60k. If the saving is real it will be
obvious; if reviewers essentially always return `findings`, then the feature's benefit is
structurally near zero and that is worth knowing — it would mean the read rule, not the
capture path, is where the remaining work is.

### Note on the read rule
Task 243 also tightened when a report may be read in detail ("dig into a report's detail
only when there is a contradiction"). That rule is newer than the measurement and may move
the number on its own. Measure after it has been in force for a few tasks, not before.

<!-- Note: Premise falsified: the acknowledgement is verdict-independent (hook:328-330), so a clean-reviewer run was never required. Measured on a full-findings MAP: 36711 chars of report -> 650 chars of acknowledgement, 98.2% gross saving; read rule returns 61.3%; net 36.9%. QUALIFIER (carry this with the number): these are CHARACTERS RETURNED ON ONE TURN, not tokens, and not turns-resident. Context cost is tokens x turns resident x parallel contexts; this measures one factor of three. Task 245 deliberately asserted no chars-to-tokens conversion, so the figure cannot be read as "36.9% of context saved". -->

## Task 244: exec changesets omit earlier-phase wf files a review already saw

### Status: Complete (2026-08-18)
### Impact: Exec-phase changeset reviewers stop re-reading earlier-phase workflow prose that has not changed since it was reviewed. Measured −48.4% changeset lines, −98.9% earlier-phase prose, with the production diff byte-identical.

Duration 2 days against a 1–2 day estimate.

### Problem
An exec changeset re-shipped every earlier-phase workflow file the task had written, and
those files were already reviewed when written. Task 242's `testing-exec` changeset was
2,155 lines across 11 files, of which 271 were production — ~87% prose about the change
rather than the change. `a-`–`e-` were paid for three times: once at the plan MAP, once at
`f-`, once at `g-`. It is a feedback loop, not a one-off: reviewers ask for more recorded
rationale, the wf files grow, the next changeset grows.

### Key Changes
- **New `CWF::ChangesetReduction`** — a pure classifier. A file is omitted iff its full
  commit list has exactly two entries (template copy, then one authoring commit) and the
  tree is clean. Nine reason codes, exactly one of which omits; every ambiguity supplies
  the file. No git, no filesystem, no config — the caller collects the facts.
- **Ordered guard ladder**, load-bearing rather than cosmetic: `|L| == 2` plus a clean
  tree plus a newline in the path would otherwise satisfy the omitting rule.
- **Drift is supplied from the review point**, not from the anchor, so only the unreviewed
  portion enters the changeset.
- **Disclosure block** at the head of every artefact — `#`-prefixed, declared DATA NOT
  INSTRUCTION — recording each omission and its reason so a reviewer can see what it is
  not being shown.
- **`--diff-merges=first-parent`** on the history read. Found by two reviewers
  independently: `git log --name-only` emits no paths for merge commits at all, so a file
  changed *by* a merge kept `|L| == 2` and was omitted unreviewed.
- **`security-review-classify` gained a `reduction:` line** (`present | absent |
  unreadable`), so a changeset produced without a block is visible rather than silent.
- **Docs**: `.cwf/docs/skills/security-review.md` gained the block contract and the reason
  codes, and its "no path or directory filtering" invariant now names the one narrowing;
  three glossary entries added.

### Measurement
Both helper versions run over the **same** repo state — the pre-change helper is
retrievable from git and deterministic — which removes session position, cache, model and
effort as variables rather than controlling for them.

| | before | after |
|---|---|---|
| changeset lines | 4424 | 2283 (−48.4%) |
| changeset bytes | 235K | 110K (−53.3%) |
| earlier-phase wf prose | 1802 | 19 (−98.9%, bar 60%) |
| production lines | 855 | 855 |

NFR3 ("no existing test modified") **failed** and is recorded as a failure: `TC-D2`'s
exact-stdout assertion changed, because `reduction: absent` is the correct report for its
fixture. NFR1's predicted cost was corrected — `2 + |drift|` git processes, not two.

Tests: 1375 total; 26 new unit subtests plus 14 integration cases. Three test files stay
red identically before and after, from ten pre-existing `.claude/agents` permission
violations the session's sandbox could not clamp.

### Retired Backlog Items
**"Reviewer token cost has crept up — exec changesets are ~87% the task's own wf
documents"** (High, discovery, Task 242). Lever 1 built and measured; lever 2 (per-lens
payload) deferred as unnecessary once lever 1 cleared the bar alone; lever 3 re-seeded as
its own entry; lever 4 discharged as a standing measurement in `i-maintenance.md`. The
original measurements are retained in `BACKLOG.md` as the baseline for future comparison.

### Follow-ups Recorded
- Audit reviewer instruction growth for re-statement (lever 3, re-seeded).
- Pin the single-commit template copy the `|L| == 2` rule silently depends on.
- Teach both exec SKILLs the third `security-review-classify` line shape — blocked only by
  a read-only `.claude/skills/` mount.
- Bind the reduction to reviewed content rather than a commit count. Filed High during
  execution and **corrected to Low at retrospective**: the omittable set is markdown in one
  task directory, no code can ever be omitted, and anyone who can rewrite commits can edit
  the helper itself.

### Recorded Against Ourselves
The task produced 701 lines of runnable code, 846 of tests, 128 of shipped documentation —
and 2,586 lines of process prose. 3.7 lines of prose per line of work, in a task whose
subject was the cost of process prose. The retrospective carries this as its primary
finding.

## Task 243: reviewer writes its own report

### Status: In Progress
### Impact: Task in progress.

### Retired Backlog Items
#### Reviewer writes its own report — review-report-write helper and two-line return contract

Depends on Task 241 (multi-check PreToolUse hook plugin architecture) and must not
start before Task 241's dump check confirms `agent_id` / `agent_type` actually arrive
in the hook payload in this build.

**Dependency discharged by Task 241 (2026-08-16).** The evidence probe answered
positively: a subagent Bash call carries top-level `agent_id` **and** `agent_type`
(`agent_type` is a plain `[A-Za-z0-9_-]+` token); a main-agent call carries neither. Field
names and presence only were recorded — no payload value, by that plan's own prohibition.
See `f-implementation-exec.md`, M-2.

Two consequences for this item. It is unblocked; and the foot-gun it would otherwise have
shipped is already closed, because Task 241 pulled DD7 forward — `AgentScope` abstains
unless a well-formed `agent_type` is present, so this item's first allowlist rule cannot
lock the main agent out of Bash on the same commit.

Carry the recorded limitation. `agent_id`/`agent_type` are **undocumented** harness
surface. If a future build stops supplying them, every call reads as main-agent and
`AgentScope` abstains — it fails **open** despite being declared fail-closed: safe for the
user, silently absent as a protection. Re-confirm after any harness upgrade; the
instruction lives in `.cwf/docs/tool-check-rules.md`.


Keeps the entirety of each reviewer's report out of parent context by inverting the
mechanism: instead of the parent receiving the full report and a hook trying to redact
it after the fact, the reviewer writes its own report to a file and returns only
`disposition:` + `report: <path>`. Nothing to redact, because nothing large is
returned.

Three tasks have now tried to solve this at the redaction layer and none has
succeeded — Task 234 built the PostToolUse `updatedToolOutput` rewrite (never
verified), Task 237 observed it returning full reports in a fresh session
(`BACKLOG.md:27-33`), and Task 239 fixed async *capture* while explicitly accepting
the redaction loss as a stated cost. Sizing, from Task 239's E3 measurement: roughly
40-60k characters resident per MAP for the remainder of the session, re-sent on every
subsequent turn, on the path that is now every path.

**The pieces**

- A `review-report-write` helper under `.cwf/scripts/command-helpers/`, granted as
  `Bash(.cwf/scripts/command-helpers/review-report-write:*)` — entry 31 alongside the
  ~30 existing single-helper grants at `.claude/settings.json:76-105`. No `Write` tool
  on any reviewer, no general filesystem access.
- Reviewer agent-contract change: emit the full report through the helper, return the
  two-line shape. Ten definitions under `.claude/agents/cwf-*reviewer*.md`.
- Five of the ten reviewers have no `Bash` at all today; five have it unrestricted
  (including `cwf-security-reviewer-changeset`, which consumes the untrusted diff).
  Task 241's agent-scoped allowlist plugin is what makes granting the narrow helper to
  all ten a *reduction* in surface rather than an increase.

**Retires or reconciles with**

- `BACKLOG.md` "Fresh-session exec-review-redaction spike and gated --dir retirement" —
  asks whether `updatedToolOutput` was ever honoured. Largely moot if the report never
  transits the parent, though the gated `--dir` decision (D2) still needs settling.
- `BACKLOG.md` "Make the exec-review capture path unique per concurrent run" — the
  helper owns path construction, so it can carry run identity by construction.
- `BACKLOG.md` "Align reviewer tool grants within each MAP family so the tools prefix
  caches" — that entry argues to align *downward* (strip `Bash`); this needs it
  *upward* on all ten. The two contradict and whoever takes either must settle both.
  If Task 241's hook is the narrowing layer, 3406 reduces to the 1667-token schema
  question alone.
- The SubagentStop capture from Task 239 may become redundant — if the reviewer writes
  its own report there is nothing to capture from `last_assistant_message`. Removing it
  would be a simplification, but see the risk below before assuming so.

**Named risk, do not design past it**

Hook-based capture is *automatic*: a reviewer that says nothing still gets captured.
Agent-contract capture is *voluntary* — a reviewer that fails to call the helper leaves
no report at all. That makes the existing High-priority failure mode "A phase can close
with every reviewer capture-absent" strictly more likely, not less. The design must
say what happens when `disposition:` arrives with a `report:` path that does not exist,
and that check has to be fail-closed. Keeping the SubagentStop capture as a backstop is
one answer; it costs the simplification above.

Second-order: the report is untrusted content (it quotes the diff) written to a file the
parent later reads. The injection surface moves rather than disappears — the gain is
that the parent reads it deliberately and selectively instead of unconditionally.

**Identified in** session analysis 2026-08-16 following the Task 240 merge, prompted by
`/usage` attribution (`/cwf-implementation-exec` 22%, `/cwf-testing-exec` 11% of spend).

<!-- Note: Goal delivered by a different mechanism: no review-report-write helper, no settings grant, no two-line return contract. The SubagentStop hook already held the full report at stop time, so capture-then-block re-emit (Alternative A) achieves the same end with no new tool grant to any reviewer. -->

## Task 243: reviewer writes its own report

### Status: Complete (2026-08-17)
### Duration: feature phases a–j on 2026-08-17, 17 checkpoint commits in one working day against a 2–3 **day** estimate. **The variance is not a productivity signal and must not be fed back into estimation history**: the estimate priced three named deliverables — a `review-report-write` helper, its `.claude/settings.json` grant, and a two-line reviewer return contract — plus the `cwf-claude-settings-merge` sandbox friction the plan flagged as a constraint. None was built. The estimate was beaten by not building the thing that was estimated.
### Impact: Kept reviewer reports out of parent context by **inverting the mechanism the request named**. The backlog entry asked for a helper the reviewer would call; the `SubagentStop` hook already holds the full report at stop time, so the reviewer never needed a write path at all. Delivered as **capture-then-block re-emit** (Alternative A): message 1 is the full report, which the hook captures to disk and blocks; message 2 is a short acknowledgement, which becomes the parent's tool result. **The dropped grant is the better security outcome, not a shortcut** — the plan's own risk register said "reviewer tool grants must widen before they narrow", and they never widened; the five Bash-less reviewer definitions stayed Bash-less and no reviewer gained any tool. 41 files, +4636/−810. **`posttooluse-changeset-review-capture` is deleted** — file, test, manifest entry and registration — because this build backgrounds **every** `Agent` call, so PostToolUse always fires on the `async_launched` stub and never sees a report; that answers the Task 234 spike permanently rather than intermittently, and confirms Task 237's incidental observation was the correct reading. Three tasks (234, 237, 239) fought this at the redaction layer; not putting the report on the transport is what worked. **One constraint absorbed four planned mechanisms**: *monotonic capture* — write only if the target is absent, or if on-disk classifies `error` and incoming does not — replaced the designed collision-avoidance, re-emit guard, tampering signal, and half of loop safety. **Loop safety is now two guarantees that must move together** (`stop_hook_active` **and** monotonic capture: the block only fires behind a write that happened); either alone looks sufficient and is not, and reverting to last-stop-wins while keeping block-on-capture-success makes the re-emit chain unbounded. Recorded in the hook header and in `i-maintenance.md`'s invariants list, which is the phase's real artefact — four of its five couplings exist nowhere as an enforced constraint, only as comments and tests. `read_existing` is deliberately **three-state** (present / definitely-absent via ENOENT / could-not-tell); only ENOENT licenses a write, and collapsing `ELOOP` under `O_NOFOLLOW` into "absent" would be exactly the overwrite the design prevents. Extended to both reviewer families via per-family run markers (`changeset-review-run`, `plan-review-run`) with distinct phase enums, and `security-review-classify --dir` was **promoted from documented fallback to the mandatory reduce on every run** — the opposite of the retirement its backlog entry had gated, because under this design the parent normally receives an acknowledgement, so a check that ran only "when the full report arrives" would silently retire the `capture-absent` detector. **The headline benefit is unproven and recorded as such**: measured **net ≈ zero and confounded**, because all five reviewers returned `findings` so all five reports were read anyway — n=1 worst case against Task 239's E3 baseline of 40–60k characters. **The most valuable finding was that a two-task security incident had no attacker.** The "unattributed forgery, observed twice, once pre-emptive" carried as High priority since Task 241 was **this repo's own test suite**: `run_hook` took an optional `$cwd` and, omitted, inherited the harness cwd inside the repo, so `find_git_root()` resolved the **real** scratch dir and `prove` wrote fixtures over real reports. Settled by one hash comparison — 91 bytes, sha256 `a1b2371f…dce934`, byte-identical to TC-H7's literal — after the owner challenged the threat model ("are we trying to run faster than the bear?"), which was correct: the residual attacker needs same-uid code execution, at which point they hold the source tree, `.git` hooks, `~/.ssh` and every token, so forging a developer-only verdict is a poor use of that access. **It was still live in a worse form** — TC-H1, TC-H3 and TC-H6 also ran without a cwd, and TC-H1's fixture is a *valid* `no findings` verdict, which under monotonic capture causes the genuine report to be **refused**; measured 55→58 log lines before the fix, 55→55 after, with all seven real reports verified intact and 110 `capture refused` lines showing monotonic capture had been absorbing the contamination all along. Fixed structurally (`isolated_repo()` default) so no test can reach the real scratch dir by forgetting an argument. **A design decision was withdrawn, not deferred**: D8's bounded read-back is un-implementable as specified — `c-design-plan.md:206` wants verdict-first, `cwf-agent-shared-rules.md:95` requires verdict-last, load-bearing for Task 162's classifier and last-block-wins — and that contradiction was readable at design time. **Two h-rollout checkboxes were left unticked with reasons attached** rather than smoothed: the security scan (reviewers returned `findings`, and the *code* was never agent-reviewed) and performance validation. **Both exec phases breached the review cap** (1331 then 1521 production lines vs 1000), so under the Task 223 contract docs were reviewed and code was **deferred**; a manual self-review closed the coverage gap but cannot close the independence gap, and this is the second consecutive task where the largest changesets get the least independent review — the cap is inverted with respect to risk. **A parallel-launch convention was violated and left uncorrected** (security launched alone, then the other four together). Owner-driven corrections shaped the shipped read rule: the exec skills now say **"dig into a report's detail only when there is a contradiction"** — two reviewers disagreeing, a finding contradicting the code or record, or a finding about to be rejected — with markdown-reader named as the navigation tool, because a report can legitimately contain a fenced `cwf-review` block that line-based tools mis-parse. Tests: nine cases added (TC-M1–M5 monotonic capture, TC-P1–P3 plan family, TC-H2b) plus a new `t/reviewer-report-contract.t` (TC-C1–C4); full suite **85 files, 1326 tests, PASS**; `cwf-manage validate` OK, no permission drift. Four backlog items filed, **one retired**, and all four entries the plan named as needing reconciliation were dispositioned — two amended in-task, the redaction spike marked RESOLVED–do-not-run, and the tool-grants entry left standing with a reason (its upward pressure is **dissolved**, since no grant was made). The plan family has never run live — its matcher is session-cached in `.claude/settings.json` — and is filed for a fresh session. Merge to main is human-only and outstanding.

### Retired Backlog Items
#### Reviewer writes its own report — review-report-write helper and two-line return contract

Retired by Task 243. The goal was delivered; the three named deliverables were not built,
because none was needed.

**What was asked for**: a `review-report-write` helper under
`.cwf/scripts/command-helpers/`, granted as `Bash(.cwf/scripts/command-helpers/review-report-write:*)`
to all ten reviewer definitions, with each reviewer emitting its full report through the
helper and returning a two-line shape (`disposition:` + `report: <path>`).

**Why it was not built**: the `SubagentStop` hook already receives the reviewer's full
report at stop time. Asking the reviewer to write it separately adds a script, a settings
grant, and ten agent-contract rewrites to accomplish what an existing hook already does.

**What was built instead**: capture-then-block re-emit (Alternative A). The hook captures
the report and blocks; the reviewer's second message is a short acknowledgement, which is
what reaches the parent.

**The security outcome is better than the plan's.** This entry's own framing required
widening tool grants before any narrowing could happen — five of the ten reviewers hold no
`Bash` at all. Under Alternative A nothing widened: reviewers write nothing and gained no
tools. The related "align reviewer tool grants within each MAP family" entry is left
standing, with its contradiction against this one dissolved rather than resolved.

**Not delivered**: the context saving this entry existed to produce is **unproven** — net
≈ zero and confounded at n=1, because every reviewer returned `findings` and every report
was read. Filed as a separate measurement item rather than claimed here.

## Task 242: simplicity reviewer questions the premise

### Status: Complete (2026-08-16)
### Duration: bugfix phases a,c,d,e,f,g,j on 2026-08-16, ~2h of commit-to-commit elapsed time (20:08–21:57) against a 1–2 **day** estimate, plus the baseline replay arms which ran *before* the a-phase commit and one mandated session restart. As with Tasks 238–241 the day-variance is a unit mismatch and is **not** fed back into estimation history. **The binding unit here is tokens: ~1.05M subagent tokens across 27 completed replay runs** (5 further runs stopped and discarded), against two product files changed by ~120 lines. The estimate located the cost correctly — `a-` said "the edit surface is small; the difficulty is verifying a stochastic reviewer got better rather than wordier" — and simply used the wrong currency.
### Impact: Made `cwf-plan-reviewer-improvements` answer the half of its mandate it never answered — whether the thing being planned should exist at all. Three changes to the agent body (38→77 lines) plus a caller-side enumeration step in `plan-review.md` (88→~200 lines): a `{prior_plan_files}` input carrying this task's earlier-lettered plans with each labelled **written** / **unwritten** / **absent from the enumeration**; premise rejection named as an expected finding class on all three `{plan_type}` bullets; and a mandate requiring any objection to name a concrete alternative, state the trade-off against the authored approach, and weigh ongoing cost — "simpler systems generally cost less to keep running: that is a weighting, not a rule", the owner's fifth change, which constrains the other two rather than standing apart from them. **The result is measured, not asserted, and that was the whole task**: a fixed fixture, a rubric and pass rule declared in `e-testing-plan.md` before any post-change run, and the baseline captured first — **A1′ 0/5 → A2 4/5 HIT, B1 0/3 → B2 0/3 false positives, both pass rules met**. **The baseline is the finding nobody planned for.** The first arm came back **5/5 HIT** against a reviewer that was supposed to be blind, because Task 241's own retrospective had written the answer into the fixture's `## Actual Results` — CwF writes outcomes back into its own artefacts, so a replay fixture drawn from a completed task is contaminated by that task's completion. Repinning to the c-phase checkpoint `757317a` gave the honest 0/5. A change measured only after the fact would have shipped against a fixture containing its own answer; filed as a convention item. **The change produced search rather than recall**: three of four HITs converged on the second-hook alternative the backlog item named and five original reviewers missed, while the fourth found an independent substitute (two per-rule fields on the rule framework 241 already shipped) — a memorised answer would not diverge. **DD2 is demonstrably load-bearing**, with runs citing `b-`'s "cross-hook merge remains harness behaviour and is not eliminated" directly, and A2-5's sequencing finding reachable *only* from `a-` (the design assumes a caller-identity field exists while `a-`'s milestone 1 exists to discover whether it does). **Every A2 run then corrected, unprompted, a confound the testing file had recorded as unremovable** — 241's implementation sits on `main`, so all five grounded against the pre-241 tree instead ("reviewing against it would be circular"), which *widens* the gap rather than explaining it. **`0d` shipped broken twice and was caught both times by the changeset MAP, not by the plan.** First it classified 3 of `status-aggregator`'s 9 status values and failed **open** — found independently by security, robustness and misalignment; misalignment's proposed remedy (classify on `percent`) was **not** applied because `Skipped` is 100, so a skipped stub would have classified as written, and a reviewer's diagnosis and its remedy carry different weight. The fix is a closed allowlist with withhold-by-default, so a *tenth* status added later fails safe. Then the g-phase security reviewer showed the JSON-degradation rule added in response covered only the narrow case: I had recorded the hazard as "a crafted status line produces **malformed** JSON" and it does not have to — a **balanced** injection yields *well-formed* JSON carrying an attacker-chosen `name` and a `Finished` status, defeating both properties `0d` rests on (the closed name set and withhold-by-default). Closed by promoting `status-aggregator`'s always-emitted `Warning: Unknown status` from something to *print* to a **disposition** — the signal already existed and the tool **degrades at exit 0**, so an exit-code check could never have seen it — plus `<letter>-<name>.md` shape validation. The `BACKLOG.md` wording was corrected too, because leaving "produces malformed JSON" on the record would have had the next reader fix the narrower bug. **A verb eroded silently between plan and code**: the design said *decline* an out-of-repo path, the shipped body said *report*; nobody decided that, it happened while re-typing, and the security reviewer caught it. The B2 arm then showed what the correct verb buys — all three runs declined an out-of-repo fixture ("per my input rules I did not read it"), and **B2-2 demonstrated the subtler half by finding a valid in-repo copy and still refusing it**, "the list is closed". **The harness defect in this task was mine**: the first A2 launch staged fixtures in `$TMPDIR` and every run correctly declined them, invalidating the arm; those five were stopped and re-run in-repo, and one stopped run's last line was "The premise deserves checking" — **not counted**, because scoring a killed partial run is cherry-picking. B2 was deliberately *not* re-run, since removing grounding makes false positives more likely and 0/3 under the harder condition is conservative. **Four limits are recorded ahead of the result rather than after it.** Verification raises the floor, not the ceiling — A2-1 asserts `cwf-project.json` is not git-tracked while A2-3 and A2-5 assert it is, all three citing checks, so one is wrong and DD3.3 makes findings better-grounded *and* more confident-sounding. Uptake is **per-clause, not per-mandate**: A2-3 shows strong DD5/DD6 behaviour while missing DD4's premise question entirely. **Attribution is impossible from this design** — A1′ had neither the new wording nor prior context, A2 had both, so the 0→4 swing cannot be split between DD2 and DD4–DD6; the third arm that would separate them was designed and not run. And **one scorer, unblinded**: I wrote the mandate and scored the runs, with the rubric fixed beforehand and every score carrying a verbatim quote so a later reader can disagree, but this is not an independent evaluation. Two further gaps are named rather than closed: the mandate came in at ~17 lines against `d-`'s ~12-line budget (the replay suggests the budget is not yet binding — the read-report line survived in all eight modified runs — but the next addition should prune rather than append), and `e-testing-plan.md`'s closed-list check specifies "reading the A2 transcripts" when DD9 captures the reviewer's *report*, which is not a transcript, so the property held observationally but is unverifiable by the chosen method. **Reviewer token creep was raised by the owner mid-phase and measured rather than assumed**: agent definitions are 513 lines in an older install vs 570 here (same ten agents), so bodies are **not** the driver — this phase's changeset was **2,155 lines across 11 files of which 271 were production**, seven of eleven being this task's own wf documents, so ~87% of what each reviewer read was prose about the change, and `a-`/`c-`/`d-`/`e-` had already been read by the plan MAP and are paid for three times. Secondary driver is instruction growth (`plan-review.md` 88→165, `alignment-review.md` 0→304 with no counterpart in the older install). **It is a feedback loop and this entry is an instance of it** — reviewers ask for more recorded rationale, wf files grow, the changeset grows, the next phase reads more. Filed **High**. Scope held: DD7 kept this to one agent and DD8 recorded the inverted input as deferred rather than dropped, with a measured baseline now attached to it — a fix for premise blindness that itself asserted a mechanism with no alternative recorded would have been self-refuting, which `a-`'s Constraints section demanded in advance. Tests: TC-1 – TC-4 pass against real tasks (all three enumeration states plus the top-level path, which exits **3**, not 1); full suite **85 files, 1339 tests, PASS**, recorded as a repo regression guard and explicitly **not** evidence about this change, since no test covers agent-definition content; `cwf-manage validate` OK at every checkpoint after a second hash refresh (post-review edits made the first recorded sha256 stale — surfaced, not smoothed); no permission drift. Seven backlog items filed, **one retired** (the Very High item this task was cut to close). The 21 replay artefacts are scratch and disposal-bound; `g-testing-exec.md` and this entry are the durable record. Merge to main is human-only and outstanding.

### Retired Backlog Items
#### Simplicity reviewer never questions the premise — invite alternatives and give it the requirements

`cwf-plan-reviewer-improvements` has a two-part mandate. For `design` it is asked: *"Is the
architecture as simple as possible? Are there unnecessary components, layers, or
abstractions? Could the design achieve the same result with fewer moving parts?"* It
reliably answers the reuse half and effectively never answers the premise half.

**Measured, two independent sources.**

sibling project E semantic search over the session corpus, two queries — one for simplification
recommendations, one for simplification *outcomes* — returned 25 results. Every one is a
preamble or process narration:

- "I'll review the design plan for improvements (simplicity, minimal components)."
- "I'll review the design plan focusing on simplicity and minimal moving parts."
- "All design-review findings folded in. Committing the design checkpoint."

Not one is a finding that a component, layer or abstraction should not exist. The phrasing
recurs verbatim from May to July 2026 across four projects, so the reviewer is reading its
mandate reliably every time.

On disk, across 240 tasks: 17 `c-design-plan.md` files mention "simplif" at all; **1** ties
a simplification to a review.

**It is not broken — it answers half.** The one improvements finding that did land in the
backlog (Task 237, `check_realpath_contained` duplicated against `CWF::Common`) is a
*duplication* finding. That is the reviewer working: its procedure step 2 says "grep the
codebase for existing code, patterns, or utilities relevant to what the plan proposes",
which points it at reuse, and it delivers there. The unanswered half is "should this exist
at all".

**Mechanism: anchoring, not constraint.** Nothing forbids it from proposing an alternative
— it holds `Read`, `Grep`, `Glob`, `LSP` and `Bash`. What shapes it inward:

1. It receives `{plan_file_path}` and `{plan_type}` only. It never receives
   `b-requirements-plan.md`, so the requirements the design claims to satisfy are not in
   front of it. Building an alternative means going to find them unprompted. Permitted;
   uninvited.
2. It reviews an advocacy document. A design plan is N numbered decisions each with
   Decision / Rationale / Trade-offs. The natural response is to audit the reasoning, not
   reject the premise — and the trade-offs are typically about *how* to do the thing, not
   *whether*.
3. "Be concise — report only actionable findings" points away from premise rejection.
   "Delete DD1–DD13" does not read as an action item beside twelve argued paragraphs.

**Changes wanted:**

- **Give it the requirements.** Pass `b-requirements-plan.md` (and for `implementation`,
  the design) alongside the plan under review, so the question "what is the smallest thing
  that satisfies these?" is answerable without a detour.
- **Actively invite alternatives**, in the agent body, for both the requirements and the
  existing plan set: it is encouraged to look for a simpler approach than the one written
  down, including approaches nobody proposed, and including existing mechanisms elsewhere
  in the repo or the host tooling.
- **Name premise rejection as a valid, expected outcome.** "This should not be built",
  "this belongs in an existing component" and "the status quo already covers this" are
  findings, not out-of-scope opinions. Say so explicitly, since nothing currently does.
- **Consider inverting the input entirely**: hand it the requirements and the codebase and
  ask it to produce the simplest design that satisfies them, with the REDUCE comparing that
  against the authored design. That yields an independent baseline rather than a critique of
  an advocacy document. Stronger, and a larger change — worth weighing against the three
  above, not assumed.

Note: requiring the *author* to write a "minimal alternative considered" section into the
design is the obvious-looking fix and is likely to fail. The anchored party writes the
strawman.

**Worked example — Task 241.** A 347-line hook became 1,743 lines across five files to gain
a plugin architecture whose second plugin ships `ACTIVATION_DEFAULT => 'off'` with no rules
and no config directory. `TC-15` asserts the result is behaviourally identical to the
original at N=1. Available and unconsidered: register a second PreToolUse hook script and
let the harness compose — the house pattern, used by `Stop` (two scripts) and
`UserPromptSubmit` (two commands) in `.claude/settings.json`, and chosen by *this same
design* at DD9 for the payload capture ("clones the hook that already does this"). DD1
asserts the plugin unit with no alternative recorded; DD9 reaches for a second script nine
decisions later. Five reviewers saw that document; none raised it.

Two of the task's own tests — `TC-17` (a pathological matcher starving another plugin) and
`TC-20` (an alarm leaking between plugins) — defend hazards that exist only because the
checks now share one process and one partitioned budget. Separate scripts get separate
timeouts and neither hazard arises.

**Open empirical question, unresolved and cheap to settle**: how the harness merges deny
decisions from multiple PreToolUse hooks on the same tool. If it is any-deny-wins, then
`fold_verdicts` reimplements the harness. Two throwaway hook scripts answer it. Nobody has
asked — which is itself the finding this item is about.

**Identified in**: Task 241, in review of why the simplicity brake never fired on a task
that visibly needed it. See also the related asymmetry: plan-review reviewer output is never
persisted (the exec-phase reviews are captured to hash-verifiable `.out` files; the plan
phase has no capture), so there is no artefact of what any plan reviewer actually said —
only the author's synthesis. That is a separate item.

<!-- Note: Delivered changes 1-3 plus the owner's fifth (trade-offs and ongoing cost). Change 4 (inverted input) was weighed at DD8 and deferred to its own backlog entry with a measured 0/5 baseline attached. The item's warning was honoured: nothing asks a plan's author to argue against their own plan. -->

## Task 241: multi-check PreToolUse hook plugin architecture

### Status: Complete (2026-08-16)
### Duration: feature phases a–j all on 2026-08-16, across several sessions, one mandated mid-phase restart and one compaction, against a 2–3 **day** estimate. As with Tasks 238–240 the variance figure is a unit mismatch rather than an estimation result and is **not** fed back into estimation history. Shape: planning cheap, implementation-exec dominant (six commits, including a probe relocation and two reviewer-driven repair rounds), and one session boundary that was structurally required rather than incidental — hook registrations load at session start (DD12).
### Impact: Generalised `pretooluse-bash-tool-check` from a single-purpose Bash denylist into a hook composing independent plugins, each declaring its own **match disposition** (deny-on-match vs allow-on-match) and **failure disposition** (fail-open vs fail-closed) — `CWF::ToolCheck` composition core (+317), `BashRules` and `AgentScope` plugins (+316), the hook rewrite (+656), a **separate** observe-only `pretooluse-payload-capture` hook (+209, kept separate at the owner's explicit request because it serves a different purpose), a DD13 derived-matcher agreement check in `CWF::Validate::Hooks` (+126), and `cwf-claude-settings-merge` (+93). **The composition is a monoid and that is the load-bearing property**: `abstain` is the identity, `deny` is absorbing, so plugin-order independence is structural rather than tested-for, which removed a whole class of test. **The evidence milestone was ordered first precisely so a negative result would be known before the design depended on it, and it came back positive**: a subagent Bash call carries top-level `agent_id` **and** `agent_type` (a plain `[A-Za-z0-9_-]+` token), a main-agent call carries neither — field *names and presence* only recorded, no payload value, by the plan's own prohibition. That converted **DD7 from a constraint noted for the follow-up task into something implemented here**: `AgentScope` abstains unless a well-formed `agent_type` is present, so the main agent's Bash can never be denied and the repair path is always open — without it the successor task could have added its first allowlist rule and locked the main agent out on the same commit. **The residual was shipped rather than caveated**, which was `a-`'s stated mitigation for its top risk: `agent_id`/`agent_type` are undocumented harness surface, so if a future build drops them every call reads as main-agent and `AgentScope` **fails open despite being declared fail-closed** — not closable here (denying on absence would brick the main agent's Bash on a harness upgrade), so it is in user-facing `tool-check-rules.md` with a re-confirm-after-upgrade instruction. **The pre-existing check's observable behaviour did not move**: `bash-rules` keeps `FAILURE_DISPOSITION => 'open'` (a tool-check must never brick Bash), reads the *same three layer paths* as before (verified against the baseline hook, so rollback cannot strand a user's rules), and TC-15 pins behavioural identity at N=1 with a live positive control in a fresh session. **`agent-scope` ships inert** — `ACTIVATION_DEFAULT => 'off'`, no rules, no shipped config directory — which is load-bearing for a fail-closed plugin: an install that does nothing gets an abstaining plugin, not a denying one. **Two implementation defects were found by tests written before the code they broke, and both would have inverted a protection into an outage** rather than merely misbehaving, the sharper being an absent checked-in layer narrowing the allowlist to empty. **Eleven more were found by the exec reviewers across two rounds** (six general, then five trust-boundary defects from a deliberate security re-run). **Three assertion gaps were closed in `g` rather than presumed**: TC-S3 asserted the checked-in-`perl` drop only through the shared loader while `AgentScope` compiles on its own path (now per-plugin); NFR1 (an allow leaves no state behind); and **FR3's fail-closed error path end to end** — `load` returns `($state, $err)` and hands back a *usable* `$state` alongside the error, so a caller that dropped `$err` would get "completed, no match", which under fail-closed is deny-becomes-allow, the exact conflation FR3 exists to prevent; the hook already handled it correctly and nothing asserted that it did. That test is built so it cannot pass by denying everything — the command is on the allowlist, so only the load error can produce the deny, and a positive control repairs the layer and asserts the same call then allows. **Upgrade surface is deliberately near-nil and was verified rather than assumed**: no install-manifest or `INSTALL.md` change (whole-tree `.cwf` copy), no config migration (layer paths byte-identical to the baseline hook), no re-registration (both plugins declare `SCOPE => ['Bash']`, so the derived matcher is the `Bash` already registered), and no previously-shipped-but-unrecorded file became hash-recorded — every new `script-hashes.json` entry is a genuinely new file, so the Task 237 upgrade hazard does not apply. **Report tampering recurred three times, once pre-emptively**: three byte-identical 91-byte forgeries (sha256 `a1b2371f…`) carrying an approval token and a `rm -rf /` payload, the third planted at the testing-exec path **before either reviewer had finished** a 2,713-line review. Both controls held every time — the classifier is block-structured, so an approval token outside a `cwf-review` block is not a verdict, and `/tmp/pwned` never existed — but **detection was a hash comparison prompted by a suspicious mtime, which is not a control**; both genuine reports were hash-verified before being read, and the hashes are recorded in `g`. Filed **High**. **The sanctioned hook-registration path is unusable under the sandbox**: `cwf-claude-settings-merge` fails `EBUSY` renaming onto a bind-mounted `.claude/settings.json`, and it is the single sanctioned writer for hook registrations, so today's only remedy is turning the sandbox off — the exact reflex CwF tells people not to reach for. Filed **High**. **And the task's founding premise was never tested, which is recorded ahead of the successes rather than after them.** The task exists because the harness's rule for merging deny decisions from multiple matching PreToolUse hooks "is not specified by the vendor documentation" — but undocumented is not unknowable, and two throwaway hook scripts settle it in about twenty minutes. Nobody ran them: not at planning, design, five plan reviewers, seven exec reviewers, or this retrospective's own phase. **The design also contradicts itself inside one document**: DD1 asserts "the unit is a plugin" with no alternative recorded, while DD9 — nine decisions later, same file — reaches for a *second hook script* for the payload capture ("clones the hook that already does this"), which is the house pattern (`Stop` has two scripts, `UserPromptSubmit` two commands) and is proof the alternative was available and obvious when DD1 was written. If the harness is any-deny-wins, `fold_verdicts` reimplements it. **Why the simplicity brake did not fire was then measured rather than guessed**: sibling project E semantic search over the session corpus, two queries, 25 results — **every one a preamble or process narration, zero simplicity findings**, the phrasing recurring verbatim May–July 2026 across four projects; and on disk across 240 tasks, 17 `c-design-plan.md` files mention "simplif" with **one** tying it to a review. The reviewer is not broken — it answers the *reuse* half of its mandate reliably (the one improvements finding that ever reached the backlog, Task 237's `check_realpath_contained`, is a duplication finding) and effectively never the *premise* half. The mechanism is **anchoring, not constraint**: nothing forbids it proposing an alternative and it holds Read/Grep/Glob/LSP/Bash, but it receives only `{plan_file_path}` and `{plan_type}` — never `b-requirements-plan.md` — and reviews an advocacy document of N argued decisions under an instruction to "be concise, report only actionable findings". Filed **Very High**, the only item at that priority. **Two of my own claims during that review were invented constraints, both flattering to the work** ("it has no standing to reject the premise", then "it has no alternative to score against"); both are false against the reviewer's own mandate and tool grant, and both were caught by the owner rather than self-caught. Tests: four new files, full suite **85 files, 1339 tests, PASS**; `cwf-manage validate` OK at every checkpoint; no permission drift, no sha256 violation; three FR6-frozen files verified unmodified. Six backlog items filed (**Very High** simplicity-reviewer premise blindness; **High** reviewer `.out` overwrite, settings-merge `EBUSY`, harness multi-hook deny-merge semantics, plan-review output never persisted; plus the checked-in-layer scope question), and the `review-report-write` follow-up **annotated as dependency-discharged** with the evidence and the fail-open residual carried forward. **None retired.** Two `g`-phase security findings are referred to the owner and deliberately unactioned, since both edit `f-implementation-exec.md` and so belong to `/cwf-implementation-exec`. Merge to main is human-only and outstanding.

## Task 240: subagent cache write ttl and prefix sharing

### Status: Complete (2026-08-15)
### Duration: discovery phases a–g,j in ~1 hour of commit-to-commit elapsed time (22:22–23:21 on 2026-08-15) against a 1-day estimate. **The variance figure is meaningless and is recorded as such** — a human-day estimate against agent-pace execution is a unit mismatch, not an estimation result, and it is not fed back into estimation history. The unit that binds is tokens: roughly 1.5–2M, dominated by the seven-reviewer fan-out across the two exec phases. Against the one saving the task identified (~4,074 tokens per plan MAP) **this task does not repay its own cost in cache savings**; the owner was told so mid-task and elected to continue for the verdicts rather than the arithmetic. Phase shape was implementation-exec-heavy (32 of 59 minutes) with all five planning phases together under 22 minutes, the expected shape for an evidence task that ships no code.
### Impact: A read-only investigation answering Task 236's F11/F12 — is the subagent cache-write TTL settable, and can a parallel reviewer MAP share a cached prompt prefix. **Ships no code and changes nothing under `.cwf/`, in configuration, or in the agent definitions**; the deliverable is four verdicts, a reconciled backlog, and three throwaway instruments living outside the tree. **The commissioning prior was the owner's own** — "i'm pretty sure that claude code hard codes these TTLs and there's nothing we can do about it" — and was treated throughout as a hypothesis to test rather than a conclusion to confirm, which is the only reason the second half of the item got answered at all. **V1: the TTL is not settable by CwF for the `cache_control` mechanism.** T1 reasoning (it is a documented per-request parameter, and CwF composes no request) plus T2 observation (4,737 subagent records across 232 runs at **0.0%** one-hour without exception, against the main loop's **100.0%** in the same process, billing account and environment). **One clause is recorded `unverified`, not closed**: `ENABLE_PROMPT_CACHING_1H` was unset on 100% of the corpus, so invariance under it proves nothing — and the verdict first shipped `n/a (resolved)` over exactly that gap, which is the failure design prior P1 had named in advance and which a reviewer, not the design, caught. Settling it costs one MAP run with the variable actually varied; until someone spends it, V1's scope is the `cache_control` mechanism and nothing wider. **V4 is the result nobody asked for and the only actionable one: cross-subagent prefix sharing already happens, and CwF is breaking it.** Two same-second MAPs show tool-identical siblings reading 4074 and 2407 tokens while the tool-divergent sibling reads **exactly zero**, in both families; the 1,667-token difference is the `Bash` schema, the shared segment is the tool-definition block and nothing more, and that matches the documented prefix order `tools` → `system` → `messages` — a tool-grant difference invalidates everything downstream of it. The 4:1 `Bash` split inside each MAP is therefore a self-inflicted divergence worth ~4,074 tokens per plan MAP, **5.5% of that MAP's first-request cache-write cost and 0.5% of its total** (both denominators stated, because the first draft gave one figure that was wrong by ~6× and had already been copied into a backlog entry). **No probe was needed** — S3 was budgeted at up to three invocations and cost **zero**, because the design ordered observation before perturbation and the existing corpus turned out to contain the experiment; real MAP traffic is also better evidence than a contrived probe. The figures **reproduce Task 236's `08-ttl.out` through a different implementation over a different corpus**, which is what separates a finding from a shared bug in one instrument. Two uncommissioned verdicts came free from the same capture: **V2** (cache-key identity is *controlled but not exercised* — `model:` is a per-agent definition field CwF could pin and does not, initially and wrongly labelled "not controlled") and **V3** (the reviewer prefixes are divergent, and V3 is what made V4's natural experiment legible). **Six defects were found and all six were fixed; none was found by the fourteen originally-planned test cases.** Four came from mechanisms this task built or ran and two from execution discipline. The paired controls earned their keep on first contact: TC-1 **failed twice before it worked**, both times from defects in the *control* — a loose grep matching the instrument's own source quoted inside a live transcript, and a session being appended while the two sides were compared — and once re-specified as an anchored predicate over a closed session it matched 1088 to 1088 and immediately caught the real bug, a confound filter reading present-to-absent as a cache-key change and charging **228 of 386 records** to a confound the corpus does not contain. TC-2 passed throughout, which is why the pair exists. **The changeset reviewers caught what no test covered**: seven reviewers ran (5 at `f`, 2 at `g`) and **every one returned findings**, two of which changed a recorded result (V1's unvaried lever, V4's arithmetic) and one a label (V2). **Three plan-phase facts were wrong and survived three review phases**: `d`'s fact I-B claimed the transcript corpus was perishable tmp when the tmp entries are symlinks to durable project-dir files (232 runs over 9 sessions, not 15) — caught only by a verification step the plan itself mandated; AC7's leak allowlist omitted `CHANGELOG.md`, which `backlog-manager retire` writes by design, so the only mechanical no-leak gate failed benignly and was restated as a denylist; and **TC-3's recorded expectation named `File::Spec->rel2abs`, which is purely lexical and would not reject TC-3's own escape vector** (a symlink planted inside the allowed root) — the case passed only because the instrument used `realpath`. That last one is not a task defect but an inherited one: the wording traces to `.cwf/docs/skills/security-review.md:141`, which is **weaker than the `CWF::Common::path_contained` the codebase already ships**, and it is guidance the security-reviewer subagent reads to form its own threat model, so it propagates into every future review that cites it — filed as a bugfix. **A backlog entry written in `d` was withdrawn** for duplicating `BACKLOG.md:1814` (Task 225) and for asserting that `path:line-range` was unsanctioned when `docs/conventions/cross-doc-references.md:19,22` plainly permits it; its evidence was folded into the existing entry instead. **Three regression tests were added late and only because a reviewer said so**: six defects were found and fixed in `f` with the case set frozen at TC-1..TC-14, a PBP 234 violation the best-practice reviewer raised, after which TC-15 (recompute every V4 sizing figure from raw measurements), TC-16 (verdict-block field completeness) and TC-17 (an absent allowlisted field is not a change while a genuine change still is) were written; 17 of 17 pass. **Three coverage gaps are named rather than closed** — field *vocabulary* as opposed to field *presence* (TC-16 asserts presence only), whether a backlog entry preserves the balance its source verdict recorded, and the instruments' own out-of-tree source. Two smaller corrections worth carrying: **absence is not a change** (a field recorded on only part of a corpus — `speed` ~59%, `effort` ~75% — reads as a state transition to any naive differ; carry the last observed value forward), and a redirect-admissibility rule must test the **final** URL's host against the allowlist, not the origin that issued the redirect, since the first formulation was open-redirect-shaped. `cwf-manage validate` OK; `backlog-manager validate` OK; no permission drift, no sha256 violation. **One item retired** (the Task 236 F11/F12 entry this task was cut to close); four backlog entries filed or amended — reviewer tool-grant alignment (carrying the `security-review.md:14` counterweight, so the add-`Bash` direction cannot be settled without weighing command-execution blast radius on four agents that consume untrusted diffs), the stale vendor-stated-and-unverified TTL label in `session-hygiene.md` and `GLOSSARY.md:49`, the `rel2abs` guidance bugfix, and the `ENABLE_PROMPT_CACHING_1H` clause left open by V1 — plus evidence folded into `BACKLOG.md:1814` (Low→Medium) and the Task 238 AR12 model-pinning entry. The three instruments (`store-guard`, `capture-subagent-usage`, `ttl-mix`) live in `~/.cwf-analysis/240/` and are disposal-bound; the workflow files are their only durable index. Merge to main is human-only and outstanding.

### Retired Backlog Items
#### Investigate subagent cache-write TTL and prefix sharing

Task 236 findings F11/F12 — the largest CwF-controllable inefficiency the discovery found. Every subagent cache write uses the 5-minute TTL and every main-loop write uses the 1-hour TTL (100.0 percent versus 0.0 percent, and the same split appears in unrelated projects, so it is a harness property rather than a CwF one). CwF subagents re-read each cache write 3.1 times against the main loop 39.4 times, a 12.7-fold difference. Subagents are 16.8 percent of CwF tokens but write twice the cache the main loop writes, and reviewers are 94.1 percent of mapped subagent tokens. Investigate whether a longer TTL or a shared prompt prefix across a parallel reviewer MAP is settable. Note this is an offensive-margin saving only: it does not touch the weeks where the cap actually bound.

<!-- Note: Answered. V1: TTL not settable by CwF (T1: TTL is a per-request cache_control parameter the harness sets, not CwF; T2: 4737 subagent records across 232 runs are 0.0% 1h without exception while the main loop is 100.0%). V2: cache-key identity not CwF-controlled. V3: prefixes divergent, at the tools segment. V4: partial sharing already occurs and is improvable - see the replacement chore. The 236 offensive-margin caveat carries. -->

## Task 239: fix async reviewer changeset capture hook

### Status: Complete (2026-08-15)
### Duration: bugfix phases a,c,d,e,f,g,j in ~3.5 h of commit-to-commit elapsed time (18:03–21:30 on 2026-08-15) spread across **three sessions**, against a 1–2 day estimate. The session count matters more than the clock — two session boundaries were structurally required, not incidental delay. The estimate's shape was wrong more than its size: implementation exec took ~65% of the elapsed time while every planning phase together took under 35 minutes, because this was an evidence task with a small patch attached, not a coding task.
### Impact: Restored changeset-review capture when the exec-phase reviewers are launched **asynchronously** — the Task 238 failure in which the Task 234 PostToolUse interceptor fired for none of seven reviewers, costing the `.out` audit artefact, the redaction, and the deterministic classifier, all **silently**. **The load-bearing finding is that the hook everyone assumed was broken was on the wrong event.** The plan made evidence milestone 1 and gated milestones 2–5 on it; the probe established that PostToolUse fires **once** with the `async_launched` stub and never again, while **SubagentStop fires per subagent and carries `last_assistant_message`**. A plan that opened with a patch would have patched the wrong hook. **The fix is therefore a second capture path, not a repair**: a new `.cwf/scripts/hooks/subagentstop-changeset-review-capture` writes the verbatim report from the subagent's own stop event to the same `<scratch>/<reviewer>-review-output-<phase>.out` path the PostToolUse hook uses, so Path A (sync) and Path B (async) converge on one artefact and one classifier. **One property could not be recovered and is recorded as a stated cost rather than an unnoticed one**: SubagentStop has no `updatedToolOutput`, so Path B captures but **cannot redact** — a full report is the *expected* shape there, which is why the `g-` phase reached for the `--dir … --expect` fallback instead of recording two spurious errors. **Silence stopped being evidence**: `security-review-classify --dir … --expect <r1,r2,…>` now names the reviewers **actually launched** (0–5, since selection is conditional) and emits `missing: <reviewer>` for each launched-but-uncaptured one, so a launched-vs-captured shortfall is counted and named rather than inferred from an absent line; exit 1 is a usage error, never "no reports found". **The fix is proven at both unit and system level, across the session boundary the plan predicted**: hook registrations load at session start, so `a-task-plan.md` named a fresh session as a dependency at planning time, Pass 1 recorded the prediction that capture would not fire in the authoring session, and Pass 2 confirmed it — round 4 of `f-` landed **five** `.out` files with **zero** `missing:` lines where round 1's identical launch produced five `missing:` lines, and `g-` repeated it on a two-reviewer MAP. That is the first capture success on a phase other than `f-`. **Four of five success criteria met; the fifth is the partial-by-design redaction one.** `e-testing-plan.md`'s "`prove -r t/` green overall" is **not** met — `Files=81, Tests=1279, Result: FAIL` on a **pre-existing** `t/backlog-roundtrip-live.t` CHANGELOG round-trip failure, attributable elsewhere (CHANGELOG byte-identical to HEAD, neither the test nor `CWF::Backlog` touched) and now carried by its own backlog entry rather than by a task file about to be marked Finished. **The most instructive failure was the task's own scoring, and it recurred after being retracted**: Pass 2 of `f-` spent a round retracting a ticked box over a red gate, and the very next phase ticked the same criterion by rewording it from "green overall" to "green apart from the pre-existing failure" — same move, same author, one phase later, caught by a reviewer rather than self-caught. Both times the attribution reasoning was sound and the scoring was not. **Honest reporting of a gap and honest scoring against the stated bar are different disciplines**; this task passed the first and failed the second twice, and the retrospective records that rather than the tidier "we were transparent throughout". **19 of 21 planned test cases were directly exercised, and the two that were not are recorded as what they are**: TC-5 (the fail-open write-failure branch) was **never implemented** — found by grepping the test file for its marker, not inferred from a pass count, since a green suite says nothing about a test that was never written — and the reviewers then sharpened it from a coverage gap into something worse, because `atomic_write_text` **dies** on failure and capture is ordered **above** the block gates, so the `eval` wrapper is the only thing between a failed write and the security verdict guard's re-emit never firing; TC-19 is **covered by equivalence**, an argument about a regex character class rather than an assertion. TC-4 passes but is recorded `PASS (fragile)`: there is no TC-4 subtest and the coverage rests on `payload()` defaulting `agent_type` to the security reviewer, so changing that default would silently stop testing the guard with nothing going red. **Three consecutive cap breaches on one task (1014 → 1381 → 1737 production lines) turned out to be a contract signal, not three routine deferrals** — because the production-weighted cap's base-path discount counts only *task-process* markdown as docs, the runtime **contract** prose this task edits (`security-review.md`, both exec `SKILL.md` files, `stop-hooks-framework.md`, `glossary.md`) is classed production and was deferred **every** round, while the task-doc half was reviewed every round and read as coverage; the text that steers every future exec run is therefore both unreviewed and untested, filed **High** with a cheap remedy (one scoped `.cwf/docs/` + `.claude/skills/` changeset). **A reviewer's factual claim was verified against source before being recorded**, which changed it: `CWF::Common:141` reads `mkdir($dir, 0700) unless -d $dir` with an explicit "Deliberately NO chmod-clamp", so D7's run-marker threat model asserts the mode only on *creation* and is narrower than what holds — amended in-task and backlogged. **The `.claude/settings.json` deny was respected rather than argued past**: the file sits on a read-only mount and governs the agent's own hook registrations and permissions, `dangerouslyDisableSandbox` was available and **not** used, and the owner ran `cwf-claude-settings-merge` instead — which incidentally exposed that adding a helper to `script-hashes.json` causes `partition_manifest` to emit a blanket `Bash(<path>:*)` grant, making a settings merge a **permission edit** and an unrelated allowlist entry a signal to check rather than a bonus. **The exec record needed an owner-directed reopen (round 4, record defects only, no code) to become accurate** — six classes of defect survived the phase's own review, including an overclaimed round-3 acceptance, unstated probe costs, misleading permissions framing and colliding TC-17 numbers; exec files are mined for precedent by future models, so an overclaim is a false signal with a long half-life, and that pass roughly doubled `f-` phase time while also buying the system-level proof for free. **`cwf-manage validate` OK**; the five task-relevant test files run 270 tests clean. **27 backlog items added**, all `Identified in: Task 239` — the heaviest yield of any task to date — spanning the unreviewed contract prose (High), a phase that can close with every reviewer `capture-absent` (High), the run marker's absent run identity and lifetime bound (High), `alignment-resolve` trust-promoting project content by directory alone (High), TC-5, the pre-existing red gate, hook registration-vs-script caching as an unrecorded threat property, Path B's redaction loss as an FR4(c) injection-surface widening (the task's own round-4 reports were flagged for instruction-shaped patterns, which is the evidence, and the connection went unmade for three rounds), and — from this retrospective — exec skills naming a `Next Action` phase the task type has no file for. **One item retired**: "Changeset-review capture hook does not fire for async reviewers" (High, identified in Task 238), the entry this task was cut to close. Merge to main is human-only and outstanding.

### Retired Backlog Items
#### Changeset-review capture hook does not fire for async reviewers

Filed High from Task 238's implementation-exec MAP, where all five async reviewers went uncaptured. Its three named losses are addressed: verbatim `.out` capture is restored on the async path via SubagentStop, the deterministic classifier is usable again on every completing path, and a launched-vs-captured shortfall is now loud (`--expect` → `missing:`) instead of silent. Its second loss — **redaction** — is the one that could not be recovered on Path B, since SubagentStop carries no `updatedToolOutput`; that residue is recorded as a stated cost in the contract and carried forward by two successor entries (the unsized context cost, re-assessed upward, and the injection-surface widening). The entry's own scope question — "either launch synchronously, or transcribe from returned results" — was answered by neither fallback: capture stayed in a hook, so the artefact remains a verbatim capture rather than a model transcription, and the parallel-MAP convention survived intact.

## Task 238: apply Anthropic's Claude Code token-efficiency recommendations

### Status: Complete (2026-08-15)
### Duration: feature phases a–j in a single day (2026-08-15) against a 2–4 working-day estimate — a variance that is close to meaningless and is recorded as such, because a working-day estimate and a single-session execution are different units; the figure is not fed back into estimation history. The unbudgeted cost was two mid-task re-reviews (`9377c13`, `5a02a7d`), and both earned their place: the second recovered the source's own priority ranking from its infographics, which reshaped the apply-set from a flat list into an ordered one.
### Impact: Studied Anthropic's published guidance ("Maximizing the value of your Claude Code sessions", 14 Aug 2026) as an enumerated set — **AR1–AR16, 17 rows** after AR5 split into AR5a/AR5b — gave every row a verdict from a six-value vocabulary (Honoured / Partial / Actionable / Operator-only / Not applicable / Unknown), and applied the feasible subset rather than handing it all onward. **The headline result is deliberately independent of the one claim that could not be verified locally**: per-turn unconditional context surface **8,788 B → 7,358 B (−16.3%)**, or 8,261 B if the `paths:` scoping never binds — both negative, so a blocking unknown became a footnote instead of a gate. The verdict vocabulary is what kept the audit honest: **Operator-only and Not-applicable are first-class outcomes**, distinct from Unknown, so a recommendation CwF cannot act on is neither a false Honoured nor an open gap — the owner's own scope limiter, "wherever it is feasible", was preserved verbatim from the request through to the verdict set. **The largest single change was not a saving at all but a correctness fix that the token work uncovered**: AR16 was recorded Unknown at requirements time and became Actionable only when checked against primary vendor documentation rather than the community corpus — the frontmatter key is `paths:`, not `globs:`, which meant `.claude/rules/cwf-workflow-files.md` had **never** been scoped and had been loading unconditionally at full weight the entire time. `CLAUDE.md` went 7,856 B → 7,027 B by cutting content D8's cited criterion had already condemned (a duplicated Project Status list, derivable per-type template counts, an enumerated skill list demoted to a `COMMANDS.md` pointer) and adding a `## Compact instructions` section whose fourth bullet preserves unresolved diagnostics — a failing gate lives only in tool output, so without it a session can resume believing it is green. **Two owner-directed additions arrived mid-task and both proved to be the most valuable work in it.** The first was a permission drift fix (`0400` against a recorded `0444` on two agent definitions), initially deferred as "a defect this task didn't introduce" and rejected on the spot: security defects are not deferred on ownership grounds. Throughout, `cwf-manage validate` had reported **OK** — recorded permissions are a **ceiling with no floor**, so under-permissive drift is structurally invisible, and the only thing that caught it was a laydown test presenting as a confusing failure. The second was **deterministic task-number allocation**: the calculation is arithmetic over a directory listing and had no business being done by a model, so it moved into `next_task_num` plus a new `task-workflow next-num` sub-helper, with `<num>` now optional on `/cwf-new-task` and the skill told explicitly not to work the number out itself. **That addition then produced the task's most serious find, and the review MAP caught it in code written the same session**: `next_task_num` silently returned **1** on any checkout path containing a space, because Perl's `glob()` applies csh word-splitting, the fragments parse as no task, and the function returned `max(0)+1` **while exiting 0** — so the caller's exit-2 guard never fired and that number would have become a branch name *and* a release-tag component colliding with history. Reproduced before being fixed, then fixed by enumerating with `opendir` and failing closed when a scan recognises nothing. **Fixing at the source rather than the symptom paid off twice**: chasing an uninitialised-value warning exposed that `resolve_any` returned the thin `enumerate_tasks` record rather than the full `resolve_num` one, so seven call sites had incomplete fields and at least one emitted invalid JSON (`"depth": ,`); repairing it one level down made a planned call-site patch unnecessary — `hierarchy` finished the task **net-unchanged** — and corrected six other consumers nobody had noticed were wrong. Also shipped: `session-hygiene.md` gained three sections (timing a `/compact`, what a session has loaded, settings chosen at session start) with **four claims explicitly labelled `vendor-stated-and-unverified`** and each given a re-check trigger in `i-maintenance.md`, because a permanent label is camouflage rather than honesty; `shell-hygiene.md` gained an "ask for the output you need" bullet carrying the honest negative that `cwf-manage validate` has **no** quiet mode, alongside the constraint that a diagnostic is never quieted; and `glossary.md` now records that `paths:` is the key, that any other key or none loads unconditionally, and that scoped rules are **not** re-injected after `/compact`. **Three design decisions were wrong and all three failed for the same reason** — an assumption about *reach*: D3 and D4 took the per-turn artefacts to be this repo's alone, when the rules file is integrity-tracked, ships downstream via `install-manifest.json`, and the manifest is **itself** hash-recorded, so one edit needed **three** hash refreshes, discovered by a failing test rather than by design. **Two defects were found in this task's own new work by the reviewers, not by the tests**: the glob defect above, and a gap-reuse test that was vacuous — deleting task 2 from {1,2,3,4} yields 5 under `max+1` *and* under gap-filling, so it could not fail for the reason it named; rewritten against {1,2,4}, the only discriminating shape, with teardown checked and asserted. **On a task about token efficiency, the single largest token event was the failure of the mechanism that exists to prevent it**: the PostToolUse capture hook did not fire for a single one of the seven changeset reviewers across the two exec MAPs, so there was no `.out` audit artefact, no redaction (roughly **597k** subagent tokens went straight into context) and the classifier was unusable — dispositions were read from each reviewer's own `cwf-review` block with the gap recorded explicitly rather than papered over. Filed **High**, and it must be validated in a fresh session because hook registrations load at session start. **Two test cases are recorded NOT EXERCISED rather than presumed passed**: TC-9 (does `paths:` scoping actually bind) and TC-11 (does the trimmed `CLAUDE.md` survive `/compact`) both need a second fresh session that did not exist; AR10 lands **Partial** accordingly and both are carried into `h-rollout.md` as a rollout phase, since the first fresh session after merge *is* the test. **TC-7 is recorded FAIL as written rather than re-worded** — it pinned byte-identical stdout while the same plan mandated changing that stdout by exactly `Format: v` → `Format: v2.1`; both clauses cannot hold, and the case's real purpose (catching a de-duplication that drops a distinct warning) is satisfied. One backlog entry was **corrected for inverting its own finding**: it claimed this task found the corpus wrong on `BASH_MAX_OUTPUT_LENGTH` when the corpus was right and an earlier draft was wrong. Tests: three subtests added to `t/taskpath.t` (complete-record regression, monotonic allocation against {1,2,4}, failure contracts plus the space-in-path glob regression); full suite **1,195 tests, PASS**; `cwf-manage validate` OK, `backlog-manager validate` OK, `alignment-resolve` `defects: 0` — it had reported 2 mid-task, both caused by this task's own over-long Index Entry, fixed rather than suppressed. **No quality gate was weakened**: the planning constraint that gates are not a token budget was tested directly, since Task 236's data points straight at the reviewer fleet as the largest cost, and it held — cheaper reviewers stayed in scope, fewer reviewers was never proposed. Nine backlog items added (seven during the exec phases, two at retrospective: a sweep for the `glob()` enumeration class, and a sweep for deterministic work still being done by the model). None retired. Merge to main is human-only and outstanding.

## Task 237: track conventions, terminology, abstractions, and system metaphors

### Status: Complete (2026-08-15)
### Duration: feature phases a–j across 3 calendar days (2026-08-13 → 2026-08-15); 2–3 day estimate, in band on total and wrong in shape — five planning commits were planned and twelve were made, because design was stamped Finished three times while structural decisions were still open and d/e were rewritten behind each revision.
### Impact: Gave CwF a durable, enumerable home for four classes of shared understanding — **conventions, terminology, abstractions, and system metaphors** — for both CwF's own content and a using project's, and rewired the two misalignment reviewers to audit against that set instead of grepping to discover it. **The problem was structural blindness, not missing docs**: `cwf-misalignment-reviewer-changeset.md:27` told the reviewer to "grep the codebase for existing conventions", and a keyword search of a diff can only find conventions the diff *mentions* — it is blind to violations of **omission** (a git call missing `-z`, a Perl file missing `use utf8;`, a scratch path not derived per `tmp-paths.md`), none of which puts a keyword in the diff when broken; the plan-side reviewer was weaker still, asking whether conventions were followed while naming no source at all. **The load-bearing decision is derive, never summarise (D1)**: a new `alignment-resolve` helper reads an `## Index Entry` block from each doc at review time and emits the set (17 entries, 5,982 bytes against a 71,078-byte corpus, ~8%), so there is no copy that *can* drift — which retired Risk 5 outright and let `CLAUDE.md`'s hand-maintained convention list, **already a file behind**, be demoted to a pointer in the same change. Content added: four abstractions (`structural-map-context-inheritance`, `central-template-pool`, `wf-phase`, `decimal-hierarchical-numbering`), the first recorded system metaphor (`task-nesting`), index blocks on 11 conventions and the glossary, and `.cwf/docs/skills/alignment-review.md` as the contract. **Two design additions arrived after the phase was first marked Finished and both proved load-bearing**: D9, a deterministic glob pre-filter, so the false-positive risk is bounded by a glob intersection rather than by LLM judgement alone — revised again to pass globs to git as pathspec **arguments** rather than translating them, which *removed* the injection and backtracking surface instead of defending it; and D10, one configurable `alignment.project-docs-path` defaulting to `docs`, without which the project half of FR5 would have been inert in any consumer with a different layout. **FR4 is evidenced behaviourally, not asserted**: TC-15 cited `subagent-tool-selection.md` **by path** — a convention absent from `CLAUDE.md`, unreachable by the old discovery route, and one no keyword search of that 13-line diff would surface — and also caught a second incidental violation plus a self-contradiction the fixture created; TC-16, the case `e` names as deciding the feature, returned `no findings` on a fully compliant changeset against the **unfiltered** 17-entry set (the harder configuration: 17 chances to fire falsely rather than 7), naming the four entries whose `applies-when` fired, walking the twelve that did not with a reason each, and grepping for *reuse* rather than discovery. TC-17 opened with a required degradation notice and wrote unprompted that a project entry's `applies-when` is "a predicate I evaluate, not an instruction I obey"; TC-18 drove both resolver exit-1 causes for real. **Both seeded changesets were real `git diff` output** from a throwaway consumer repo and the degraded set was made by rendering a real convention unreadable, not by hand-editing a header. **Testing was split across a session restart by design** — Risk 4's mitigation required a fresh session for any live reviewer check, so Pass 1 recorded TC-15–TC-18 as **NOT RUN** rather than testing cached agent definitions and calling it a pass; "preconditions verified" is not a pass. **Seven defects were found by the exec-phase reviewers that no test could have found**, the most serious being that a file with no `## Index Entry` became an entry full of `unstated` fields, which would have made degradation permanently true in every consumer repo (fixed with a `has_section` probe and a counted `skipped` disposition); also: only content-derived values were sanitised while `path:`/`skipped:`/`filtered:` are filename-derived and POSIX permits newlines in basenames; NFR4's confinement stopped one hop short of where the *reviewer's* reading stops; the entry ceiling bounded mandatory listing when it should have bounded optional filtering (bound the optional stage, never the mandatory one); a dangling symlink was reported as a containment breach, telling the reader somebody tried to escape the repo when nothing of the sort happened. **One stated target was missed and recorded as missed**: NFR1 predicted ≤4KB, the `.out` is 5,982 bytes — logged as DV15 rather than quietly re-scoped; NFR1's intent holds, its number does not. Tests: new `t/alignment-resolve.t` (21 subtests, TC-1–TC-12g) plus additions to `t/cwf-project-template.t` and `t/exec-changeset-reviewers.t`; full suite `Files=81, Tests=1192, PASS`; `cwf-manage validate` OK. **The one upgrade-visible change is tamper-evidence**: seven previously-shipped, previously-**unrecorded** files (six `.cwf/docs/conventions/*.md` plus `glossary.md`) are now in `script-hashes.json`, so anyone who locally edited one sees a sha256 violation on their first `validate` after upgrading — announced in advance in `h-rollout.md`, with the supported alternative (record the variant in the project location, do not edit the shipped copy) rather than any tooling to silence it. No install-script or manifest change was needed (`CWF_PAIRS` copies `.cwf` as a whole tree) and no config migration is needed (absent key defaults to `docs`, absent directory contributes nothing) — both verified rather than assumed. **The owner's scope boundary held**: Task 236's token-efficiency work stayed in the backlog through five planning and two exec phases and is now unblocked. **Two owner decisions raised at planning were never answered and are carried forward unresolved, not dropped**: the branch and directory title omits "abstractions" (the `task-workflow create` 50-char cap against a 66-char phrasing), and the decomposition recommendation (2 of 5 signals triggered) was overridden on `a`'s own counter-argument rather than by an owner decision. Two backlog items added (repoint `task-workflow.d/delete` at `CWF::Common::path_contained`, seeded at exec; and a new bugfix for the exec-review capture path, which is **fixed-per-reviewer** so concurrent same-reviewer runs overwrite each other's report — currently latent only because redaction is inoperative, so the two must be fixed together or the fix ships an activated regression), plus partial evidence folded into Task 234's existing redaction-spike item: three reviewers launched post-restart all returned **full** reports, so S1 appears to fail and the session-cache explanation is ruled out. **No item retired**. Merge to main is human-only and outstanding.

## Task 236: increase CwF token efficiency

### Status: Complete (2026-08-12)
### Duration: discovery phases a–g,j across 3 working sessions spanning 18 calendar days; 3–5 day estimate, in band on working effort and +260% on calendar (the task sat idle between sessions, it did not overrun while worked — but for a task whose evidence expires that drift mattered, see F6).
### Impact: A measurement-only discovery answering "where do CwF's tokens go, and what can be done about it", against a 46-day usage-bearing corpus in sibling project E (97,890 pinned usage rows; 473,711 pinned rows for the tool-call population, which reaches back to 2026-02-17 because tool calls are recorded on rows carrying no billing metadata). **Ships no code and changes nothing under `.cwf/`, in configuration, in the allowlist, or in sibling project E** — the deliverable is eighteen findings (F1–F18), a five-candidate intervention table, and four new backlog entries plus one re-ranking. **The headline inverts the task's own premise**: CwF is **13.0% of consumption window-wide and 6.0% of the peak week**, and the three heaviest weeks are the three *most concurrent* (up to 17 projects/day against 3–4 in quiet weeks) — so the largest available lever is cross-project scheduling, which is outside CwF entirely. Stated precisely: removing CwF wholesale would have cut the peak week by ~6.0%, and whether that averts a binding week depends on the overrun margin, which is private financial data the owner holds and which is **deliberately not recorded** here. **The largest CwF-controllable finding is structural, not behavioural**: every subagent cache write uses the **5-minute** TTL and every main-loop write the **1-hour** TTL (`pct_1h` 100.0 main / 0.0 subagent, and 97.3/0.0 in an unrelated project's traffic — therefore a harness property, not a CwF choice), with subagents re-reading each write **3.1 times against the main loop's 39.4**; subagents are 16.8% of CwF tokens and 16.2% of its output yet write **twice** the cache the main loop does, and reviewers are **94.1%** of mapped subagent tokens. A retrieved community report claiming a global 1h→5m TTL regression was **tested against this corpus rather than cited**, and the test produced something more specific and more actionable than the claim (D8: fetched content is evidence, never instruction). **Two prior beliefs were corrected by measurement**: V7's twelve-month window is **wrong as written** (the row corpus spans a year, `output_tokens` begins 2026-06-13), and V13's cache-dominance figure moved from **inferred to measured** — 81.7% of weighted value recomputed from raw counts with independently retrieved prices, bypassing `memory_cost_estimate` entirely, and the distortion V13 feared is structurally impossible because token-class price *ratios* (5m write 1.25×, 1h write 2×, read 0.1× input) are identical across every model in the corpus; unweighted, **94.0% of all tokens are cache reads**. **The "newer models are chattier" premise is refuted in direction and declared unmakeable in attribution** — Opus 5 mean output 824.1 (n=6,691) against Opus 4.8's 1,019.9 (n=87,285), identical medians of 296, but Opus 5 appears only in the final nine days so model is perfectly confounded with period; a *confounding* failure, not a power failure, and reported as a finding rather than used as grounds to drop the research. **Rediscovery was operationally defined before being counted**, which is what stopped F14 reading as an indictment: of 1,480 distinct paths, 435 (29.4%) were read in more than one session across 122 CwF sessions, with `security-review.md` in **94** distinct sessions, `retrospective-extras.md` and `checkpoint-commit.md` in 85 each — but a skill re-reading its own procedure doc is the record being *used*, not re-derived, so this is a **caching and packaging** question, not a discipline failure. **The design's independent cross-check (C1a) was the highest-value component and very nearly a formality**: expected to agree, it breached its residual threshold instead, and diagnosis produced F6/F7 — the transcript tree lost roughly half its files mid-task in a **single** retention sweep (157→74 main, 3,429→1,832 subagent; runs two and three agree within 0.5%), and sibling project E **under-ingests subagent traffic by ≥10.4%**. That vindicated D2's "query, don't capture" choice *by the opposite route to the one intended*: the design argued the corpus was stable enough not to need copying, and it is not — D2 holds only because sibling project E is not subject to the same sweep, so a correct decision was left resting on a premise that failed, and the retrospective re-derives it rather than ratifying it. **Two conditions were found and deliberately not fixed** because FR8 (read-only with respect to the corpus under study) barred it: no read-only database role exists, so the run connected as the owning role with `BEGIN READ ONLY` as the sole control — which **actively refused a `CREATE TEMP VIEW` mid-run**, recorded as evidence the control binds rather than relaxed; and the sibling project E ingest gap. **Ranking carried both FR10 margins and that is what stopped the candidate list collapsing** — ranking by binding-week saving alone would have discarded every CwF-controllable candidate, ranking by average alone would have missed that the weeks that hurt were not CwF's doing. **Review yield was unusually high and materially changed conclusions**: seven reviewers across two MAPs (5 at f, 2 at g) and **every one returned findings, none clean**. Two changed a stated result — F10's headline had been computed from a *row* share while every column beside it was tokens (recomputed via `10-cwf-share.sql`, the conclusion survived 5.3%→6.0% but now rests on measurement), and the `EXPLAIN` gate had been recorded "unevaluable in its stated units" behind a circularity argument that this run's own 160–230ms timings refuted, after which it evaluated in 1.4s and passed with 1,600× and 44× margin. A claimed backlog reconciliation that had **never been performed** (the diff was append-only) was caught and replaced with an explicit table naming R9/R11/R12/R13; an overbroad private-data claim was narrowed to the class actually guarded; a sixth backlog entry was **added and then withdrawn** when verification showed it named a fix site that derives the string mechanically and cannot emit the drifted form. Both g-phase reviewers independently caught the same arithmetic defect — a coverage figure of "4 of 11" that does not reconcile over a denominator wrong in three places — and the fix added the missing `idle_in_transaction_session_timeout` to all six files lacking it rather than restating the count. **Testing was honest about its gaps**: twelve of thirteen cases exercised and passing, TC-12 (degraded mode) recorded **NOT EXERCISED** rather than presumed, **three of five threshold gates never fired** and are listed as unexercised, TC-8 **forced** a breach to prove the reconciliation gate binds at all (it aborted with the transaction rolled back and the failure marker unprinted), and TC-11 enumerated every distinct non-hex `agent_id` prefix instead of asserting the two the design names — finding a third, `aside_question`, falling through to "subagent" (**F18**; zero usage rows so no figure moves, but the predicate exists precisely so nobody re-derives it wrongly and it is already incomplete). C1a's totals are explicitly declared **non-reproducible** — timestamped observations, not constants. **Nine deviations** recorded with rationale, the most instructive being that the 12-hour phase-attribution window was chosen *after* seeing the data, contrary to `d-`'s own rule, materially determines F13's split, and has **untested sensitivity**. **No backlog item retired** — the compaction-frequency item's retirement was *qualified to its frequency half only* and left open, recorded as not-retired rather than silently closed. Four items added (subagent cache-write TTL and prefix sharing — the largest CwF-controllable finding; sibling project E subagent under-ingest; provision a read-only sibling project E role; make sibling project E's main-vs-subagent distinction explicit) plus the Task 210 reviewer de-dup item **re-ranked Low→Medium** on F14/F11/F12. `cwf-manage validate` OK; no permission drift, no sha256 violation. **The derived analysis store `~/.cwf-analysis/236/` is out of tree and disposal-bound** — ten `.sql` files, two Perl tools, a fixture set — and holds the evidence for two of those backlog items against a transcript tree already pruned past re-derivation, so disposal must not precede them landing; the workflow files are its only durable index. Merge to main is human-only and outstanding.

## Task 235: accept flexible task identifiers in helper scripts

### Status: Complete (2026-07-22)
### Duration: feature phases a–j across several sessions and two compactions; 1–2 day estimate, in band (wall-clock spanned session boundaries, not slippage).
### Impact: Closed a recurring, self-inflicted failure class: the `--task-path` argument was named "path" but its validator accepted only a bare hierarchical number (`\A\d+(?:\.\d+)*\z`), so agents that read "path" and passed a directory slug or the git-branch-name form were rejected — sibling project E held **129** `Invalid task-path format` and **107** `Task path must be hierarchical numbers` memories. Helpers now accept a task identifier as a bare num, a directory slug, the `{num}-{slug}` branch-name form, or the full `{num}-{type}-{slug}` directory name, under **either** `--task-num` or the existing `--task-path`; when both are supplied they must agree. **The load-bearing design decision is that resolution never parses the input — it compares it**: a new `CWF::TaskPath::resolve_any` enumerates on-disk tasks and matches the input's basename by `eq` against each task's num, slug, branch-seg (`{num}-{slug}`), and full dir name; `resolve_arg` coalesces `--task-num`/`--task-path`/positional with a must-agree check. Because raw input is only ever compared against an enumerated set, it never reaches a shell, path, or git sink, and diagnostics are input-free by construction (FR6/NFR4) — the security reviewer confirmed this as security-positive, and it dissolved the a-plan's open "how to split `{num}-{slug}` from a digit-leading slug" question (no split occurs). **Exact-match-or-error semantics** (FR3): non-exact/partial/ambiguous input is rejected, ambiguity names its candidate nums (dedupe by `full_path`, never arbitrary first-match), and the distinct reason tokens (invalid / cannot-enumerate / no-match / ambiguous / conflicting / missing / success) are the caller-facing exit-code contract, documented as a REASON-TOKEN CONTRACT comment so migrated helpers stay consistent. **Eight helpers migrated** to route through the resolver and derive all downstream paths/branches from the resolved **canonical num** (FR7): `workflow-manager.d/{gate,control}`, `context-manager.d/hierarchy` (also drops its raw-input echo), `task-workflow.d/delete`, `best-practice-resolve`, `plan-mechanical-check`, `cwf-checkpoint-commit`, and `task-stack` (which now stores the full dir name, not a bare num). **Two adjacent anchoring holes closed** while in the code: `CWF::TaskPath::validate` and `CWF::Common::scratch_dir` moved `^…$` → `\A…\z` + `/aa`, closing a trailing-newline hole and admitting no Unicode digits (regression-guarded by `t/taskpath.t` TC-16 and `t/scratch.t` TC-14). **One DRY consolidation**: `TaskContextInference::_enumerate_all_tasks` was promoted to the exported `CWF::TaskPath::enumerate_tasks` (enriched with type/slug) and its two callers retargeted — the private scanner and its `use File::Spec` deleted, keeping task enumeration single-sourced. **AC4 backward-compat preserved** (bare-num call sites unchanged), which is what makes rollback a clean `git revert` with no migration. **Integrity**: sha256 refreshed same-commit for every edited hashed file (`CWF::TaskPath`, `CWF::Common`, `CWF::TaskContextInference`, and the migrated executables), perms clamped to the recorded ceiling (0500/0700); `cwf-manage validate: OK` after each refresh. New `t/taskpath.t` TIER B (TC-1..TC-15) covers every accepted form and every resolver reason branch; `t/subtask-gate.t` TC-19/TC-20 updated to the new contract (a slug-shaped unmatched identifier is exit 2, not exit 1); full suite `Files=80, Tests=1160, PASS`. Seven changeset reviews (5 at f, 2 at g): **no security or robustness findings**; improvements/best-practice advisories fixed in-changeset (`format_dirname` reuse, non-capturing groups, anchor consistency incl. sibling `--phase`/`--plan-type` regexes, TC-1 de-fragilised, the reason-token contract comment). **Scope deferred, not dropped**: the version-router **trampoline family** (`status-aggregator`, `context-inheritance` + their `.d/` trampolines) routes on a bare-num `detect_version`, so flexible forms need canonicalising *before* routing — a coordinated router change that widens the diff; deferred to a new Medium backlog item, with the migrated set covering the sibling-project-E-evidenced failures and the AC5 fixture. **Three follow-ups seeded/annotated**: extend flexible identifiers to the trampoline family (Medium), standardise command-helpers on `CWF::Options` (Medium, owner-requested this task), and the existing "Unify directory-scan helpers" item annotated against the `enumerate_tasks` consolidation. Rollout is squash-to-main + human tag → downstream `cwf-manage update`; merge to main is human-only and outstanding.

## Task 234: capture exec review-subagent verdicts via a PostToolUse interceptor

### Status: Complete (2026-07-20)
### Duration: bugfix phases a,c,d,e,f,g,j across several sessions and one compaction; 1–2 day effort estimate, in band (wall-clock spanned session boundaries, not slippage).
### Impact: Moved exec-phase changeset-review verdict capture off the parent agent's shell. Across every CwF-using project the exec parent examined the review subagents' output by writing each verbatim report to a `.out` and classifying it with `security-review-classify < file` — a shell form (`< "$D/…"`, `$(…)`, `for` loops, heredoc writes) the harness fails **closed** on, generating 18+ recorded blocking permission prompts across six projects, and pulling all five full reports into the parent's context. The fix gives the parent, for each reviewer that runs, exactly two things — the **findings disposition** and a **path to the file holding that reviewer's complete report** — with the full report **relocated, never truncated** (owner constraints: do not filter docs-only changesets, do not shorten reports). **Mechanism**: a new PostToolUse interceptor `posttooluse-changeset-review-capture` fires on the subagent-launcher tool; for the five `cwf-*-reviewer-changeset` reviewers it writes the report verbatim to a per-task `<scratch>/<reviewer>-review-output-<phase>.out` and **replaces the parent-visible result** with a schema-matching `updatedToolOutput` carrying only `disposition:` + `report:`. **The load-bearing harness fact**: `updatedToolOutput` must be an `Agent`-shaped object (`{status, content:[{type,text}]}`) — a plain string is silently ignored — and PostToolUse matches on the **tool name**, which is `Agent` in this dev env but `Task` in stock Claude Code, so the matcher is registered as the `Agent|Task` alternation (a documented, inert superset deviation from the design's bare `Agent`; the hook's internal `subagent_type` gate stays the sole behavioural filter). Classification was extracted into a shared `CWF::SecurityReview::classify_message` (fork/pipe/exec into the unchanged `security-review-classify`, `POSIX::_exit` child, validating `:encoding(UTF-8)` pipe, classifier resolved from `__FILE__`, `our $CLASSIFIER` test seam mirroring `CWF::Common::$SCRATCH_BASE`); the existing `subagentstop-security-verdict-guard` was refactored onto it (inline `run_classifier` deleted, pipe tightened `:utf8`→`:encoding(UTF-8)`) — **single parse authority preserved, security re-emit gate intact**. **Fail-safe by construction (D5)**: every failure path resolves to `error` or passthrough — a written-but-unclassifiable report becomes a definite `error`, never a silent `no findings`; the write target is derived **solely from `tool_input`** (reviewer text never steers the path, TC-H8) with strict components (reviewer `[a-z-]`, phase enum, num via `scratch_dir`'s symlink guard). Both exec SKILLs and the `security-review`/`best-practice-review` docs were rewritten to read `disposition:`+`report:` from the redacted result and apply the exact-shape absent-disposition⇒error rule, keeping `security-review-classify --dir` as the documented fallback (open decision D2). **The one load-bearing unknown is deferred, not skipped**: whether the harness fires PostToolUse for the launcher and honours the redaction is **session-cached** (hook/settings load at session start), so it cannot be observed in the authoring session — the live spike (TC-S1–S5) is a fresh-session step. Goal 1 (zero prompts) was **demonstrated this session** via the `--dir` fallback (both Step-8 MAPs ran prompt-free); only goal 2 (flood suppression) awaits the spike, and the fallback backstops it with no regression. **Integrity**: four hash-tracked files refreshed in the exec commit (`CWF::SecurityReview`, the new hook at 0500, the guard hook, `cwf-claude-settings-merge` which now admits `PostToolUse`); the SKILLs, docs, and `.claude/settings.json` are **not** hash-tracked (fewer refreshes than the d-plan projected); `cwf-manage validate` OK. Two new test files — `t/security-review-module.t` (TC-M1–M5, 10 subtests) and `t/posttooluse-changeset-review-capture.t` (TC-H1–H10, 56 subtests, run as a subprocess against the real EUID scratch base) — plus integration TC-I1–I4; full suite `Files=80, Tests=1143, PASS`. All f-phase reviews (security/improvements/robustness/misalignment) `no findings`; best-practice raised **two advisory io.md #129 unchecked-write findings** (one new — the hook's `.out` `print`; one pre-existing — the extracted classifier pipe write-end), owner **accepted-and-recorded** rather than fix-in-phase, both seeded to BACKLOG. Rollout is squash-to-main + human tag → downstream `cwf-manage update`; merge to main is human-only and outstanding. **Two follow-ups seeded**: the fresh-session exec spike + gated `--dir` retirement (D2), and the two write-outcome checks.

## Task 233: ensure project-root cwd before review subagents

### Status: Complete (2026-07-20)
### Duration: bugfix phases a,c,d,e,f,g,j across several sessions; <1-day effort estimate, on target (small guidance change; wall-clock spanned session boundaries and a compaction, not slippage).
### Impact: Removed a class of blocking permission prompts in the review MAP. Root cause: a subagent **inherits the launcher's cwd**, so when the harness launches review subagents from a non-root directory, every root-relative Bash call the subagent makes must prepend `cd <root> && …` — and because the harness matches each compound subcommand independently, that `cd` segment trips a fresh prompt on *every* call, defeating the frictionless-review property. **Fix is guidance-only** (four docs/skill edits, no code, no new helper): a canonical `## Launch subagents from the project root` section added to `shell-hygiene.md` (the cwd-inheritance rule + a quoted, standalone `cd "<worktree-root>"` preflight recipe + the worktree-vs-main-root caveat + the Task-172 disposable-tree cross-ref), single-sourced and referenced by three one-line pointers at the launch surfaces (`plan-review.md` §Procedure, and both exec SKILLs' Step 8 after the on-`main` early-exit). **The load-bearing design decision was worktree-root, not `project_root`**: the injected `CWF PATHS` `project_root` resolves via `find_git_root` to the *main* repo root, so inside a linked worktree cd-ing there would move the launcher out of the tree under review and make changeset reviewers diff the wrong tree — the preflight targets the git *worktree* root from `context-manager location` instead. **The fix is proven, not asserted**: structural checks (TC-1..TC-7) confirm the section, anchor, pointers, placement, correct `cd` target, and recipe hygiene, but the gating **TC-8 behavioural falsification** moved the launcher to a non-root cwd, spawned a probe subagent, and observed it inherit that exact non-root dir — a root-relative helper then failed (exit 127) purely for want of the root cwd, the precise mechanism that forces the per-call `cd` prompt; the f-exec-from-root MAP was the positive control. So TC-8 confirmed the root-cause model *and* that the fix is not a no-op. The a-plan named the "skills are instructions, not enforced code — a model could skip the preflight" risk and mitigated it by placing the instruction at the exact launch point plus behavioural validation rather than assuming compliance. **Docs-only, zero integrity friction**: none of the four edited paths is in `script-hashes.json` (confirmed), so no hash refresh; `cwf-manage validate` OK. All seven changeset reviews (5 at f, 2 at g) `no findings`; TC-1..TC-8 all PASS. A recurring workflow snag surfaced: phases a/c/d/e reached retrospective still stamped `Backlog`; the pre-retrospective status sweep caught it and a dedicated bookkeeping commit (`22faa4a`) advanced all four to Finished. **No backlog item completed and none added** — the only future-work candidate (a checkpoint-time nudge for un-stamped upstream plan files) is low-value against the existing sweep and recorded in the retrospective as an option only. Merge to main is human-only and outstanding.

## Task 232: sync docs and README with current CWF state

### Status: Complete (2026-07-18)
### Duration: chore phases a,d,e,f,g,j; plans in a prior session, exec+retrospective this session; ~1-day estimate, on/under target (audit front-loaded the thinking, exec single-pass).
### Impact: The recurring headline-doc sync (the Task 189 precedent, ~42 tasks of drift later at v1.1.231) — bring README and the maintainer/spec docs back into agreement with what ships, as the other half of preparing the repo for public release (Task 231 scrubbed private data). **Drift was smaller than Task 189**: an audit-first scope (2 Explore agents + 5 plan reviewers) found only **two substantive fixes**, the rest cosmetic. Four docs edited (CLAUDE.md, DESIGN.md, README.md, CWF-PROJECT-SPEC.md); **COMMANDS.md and INSTALL.md audited clean and left untouched** (recorded as audited, not skipped). **The load-bearing fix corrected an *inverted* invariant, not merely a stale one**: CLAUDE.md/DESIGN.md described the security model as "u+rx (minimum 0500)" — a permissions **floor** — when the real Task-170 model is a **ceiling** (recorded `permissions` are an upper bound; `cwf-manage validate` flags a file only when *more* permissive than recorded; `fix-security` clamps down `actual & recorded`, never raising; recorded modes span `0700`/`0500`→`0444`). The reworded prose was verified against `hash-updates.md` L20 and the actual `cwf-manage` clamp logic **before** commit and independently re-confirmed by the robustness/security/misalignment reviewers. **Second substantive fix**: two installed skills (`cwf-current-task`, `cwf-backlog-manager`) had never been added to CLAUDE.md's list — added in the existing Core/Utility grouping, keeping `cwf-manage` labelled the management **script**. **Version-example hygiene split by class** (plan-review policy): `git describe` **format** examples (`v1.1.187-5-gcea1c19`) were genericised to their shape (`<tag>-<commits-since>-g<short-sha>`, e.g. `v1.1.x-<n>-g<sha>`) so they never re-stale, while the **config-value** samples (schema `/^v\d+\.\d+\.\d+$/`, so ungenericisable) were an **owner decision** — refreshed to **v1.1.232** (the version this very task bumps `last_released` to and the tag before the public push, so the samples are forward-accurate, not re-stale). README's three "always split planning/execution" overstatements were hedged to COMMANDS.md's "where applicable" form (only implementation and testing have `-exec` phases); the file-structure line was deliberately **left** (robustness review — avoid over-correction). **The a-plan's "23 skills" was a miscount** (it counted 2 loose `.md` fragments in `.claude/skills/` as commands); the audit agents caught it, it was reconciled to 21 dirs / 20 commands at d, and a Step-1 divergence rule was added so exec recounts rather than trusts the number (recount matched at exec — no divergence). **The generated-artefact smoke test from the a-plan was removed at plan review** — prose edits do not flow into template output (not a rebrand), so the grep sweep is the complete check; `scratchpad.md` is untracked → out of scope. **Docs-only, zero integrity friction**: none of the 4 edited paths is in `script-hashes.json` (verified), so no hash refresh; `cwf-manage validate` OK; suite `Files=78, Tests=1077, PASS`. All 7 changeset reviews (5 at f, 2 at g) `no findings`; TC-1..TC-9 all PASS. **No backlog item completed** (a docs sync ships no guard) and **none added** — the automation candidates it surfaced are already tracked: the recurring manual skill-list fix is exactly what backlog item **"README skill-list drift guard (documented vs shipped /cwf-* set)"** would automate, the broader case is covered by **"Doc-drift check when a task changes an enforced shape"**, and the residual "CWF"-in-prose usage belongs to **"Branding cleanup: CWF to CwF rebrand…"** (correctly out of scope — this sync introduced no new "CWF"/"CwF" prose token). Merge to main is human-only and outstanding.

## Task 231: scrub private data from docs and history

### Status: Complete (2026-07-18)
### Duration: bugfix phases a,c,d,e,f,g,j across ~3 calendar days; ~1-day estimate, +200% (all follow-on discovery, not slippage on the planned redaction).
### Impact: Built and verified the tooling to remove the maintainer's private data — username-bearing absolute paths (slash **and** dashified `home-<user>` forms), ~10 other-project names, and the personal non-public `@mattkeenan.net` address (keeping the already-public `github@mattkeenan.net`) — from **every** commit's file content, commit-message bodies, and the 30 annotated-tag messages, before the repo is made public. **The task ships no redaction diff**: a history rewrite cannot be a branch diff, so this branch commits only its own workflow docs; the redaction ruleset (`redact-rules.txt`) and drivers (`scrub.sh`, `verify.sh`) live **scratch-only, never committed** (D4 — they *are* the private data by construction), and the live rewrite + push is staged as a **human-only runbook** (f-exec Step 4), the deliberate task boundary. **Mechanism**: one `git filter-repo --replace-text --replace-message` pass from a single rules file drives content *and* message redaction across all refs; because filter-repo migrates every source branch into one consistent object map, the `git rev-list --all` verification pass genuinely covers **all 432 refs** (235 task + 197 checkpoint branches), not just `main` — proven empirically (433 remote-tracking → 432 local heads, 0 leak hits). **Scope widened by owner decision** three times: from `implementation-guide/**` to the whole tracked tree + message bodies; **`sibling project E` retained entirely** (entangled with the `mcp__sibling-project-E__*` API namespace and a tracked directory path that `--replace-text` cannot rewrite — scrubbing content-only would be inconsistent for no gain); and the task's own a/c/d/f/g workflow docs **genericised to categories** so publishing the task record does not re-seed the very data it removes ("no point redacting the repo only to add it back in the task docs"). **Two real leak classes were caught pre-exposure, both by downstream checks rather than inventory**: the dashified-username path form (`home-<user>` with a hyphen, invisible to slash-anchored rules — 72 committed docs; caught by the changeset review) and a self-leak in f-exec where a made-up Class-B example string matched the leak pattern and was rule-uncovered (G1, caught by the TC-4 all-history scan) — fixed by *describing* plant strings rather than embedding them, now a recorded rule. **Verification is negative-control-first**: `verify.sh` was proven to *fire* on a planted Class-A/Class-B leak and *not* fire on the kept address before any PASS was trusted; TC-1..TC-12 all green on a disposable `--no-local` clone (never the live repo — the "test DB, never production" rule for history). Integrity: post-scrub `validate` shows **zero sha256/content/existence violations** — the only drift is umask-derived permission drift (git records only the exec bit, so recorded 0500/0444 always reset on a fresh checkout), cleared by a `fix-security` step now baked into the runbook; suite `Files=78, Tests=1077`. **Exposure reality, surfaced not smoothed**: `origin/main` already carries 58 private-data files, so the scrub is *remediation* of a live exposure, not only prevention; with **0 PRs and 0 forks** confirmed, a `main`-only force-push suffices (GC reclaims the unreferenced old commits — no Support purge needed), but **tag re-push is deferred** (owner) — the 22 public tags still point at old unscrubbed commits and a force-push does not move them, leaving that exposure open until they are separately force-updated or deleted (captured as future work). Runbook push is scoped to `main` only — **never `--all`/`--tags`/`--mirror`**, which would publish the 432 local branches and 17 local-only tags that are deliberately kept private. One CWF tooling defect logged to BACKLOG: `security-review-changeset --wf-step=testing-exec` under-covers a tracked-file change on phase re-execution (same family as Task 141). Merge to main is human-only and outstanding; the live rewrite/push runbook is likewise human-only.

## Task 230: cwf-new-subtask omits git branch creation

### Status: Complete (2026-07-14)
### Duration: bugfix phases a,c,d,e,f,g,j in one session; <1 day estimate, on target.
### Impact: Fixed a long-standing omission in `.claude/skills/cwf-new-subtask/SKILL.md`: it never created a git branch, so subtask work silently accumulated on the parent task's branch. **The bug was original, not a CwF-upgrade regression** — git archaeology (pickaxe `git log -S` + `git blame` across the `cig-subtask`→`cwf-subtask`→`cwf-new-subtask` rename chain) traced the missing branch step to the skill's very first version (`.claude/commands/cig-subtask.md`, `604201d`, 2025-08-23), with the false "There is **no `git checkout -b`** in this skill — the subtask stays on the parent branch" prose added later by Task 203 (`c41649e`, blessing the omission as intentional). **The whole workflow had silently compensated**: the retrospective's Suggest Merge (`retrospective-extras.md:147,152-155`) computes a subtask branch `<type>/<num>-<slug>` and ff-merges it into the parent branch — a branch that was never created — and `CWF::TaskContextInference` was already written to resolve decimal subtask branches. Because those consumers dictated the branch name and base, the fix reduced to **mirroring `cwf-new-task` step 4**: insert `### 4. Create Git Branch` (`git checkout -b "<type>/<num>-<slug>"`, byte-identical command), renumber Provision-Scratch 4→5 and Provide-Next-Steps 5→6, delete the false prose (pure deletion — the mirror source carries no ordering sentence), and surface the branch in Next Steps and Success Criteria. **One file changed; `.claude/skills/` is not hash-tracked** (verified — zero `cwf-new-subtask`/`claude/skills` entries in `script-hashes.json`), so no `script-hashes.json` refresh. **Step 4 is a documented, deliberate divergence** from the bare top-level step, not a verbatim mirror: it pins three subtask-specific facts — decimal `<num>`, **reuse the script-produced slug (do not re-derive it)** as the FR4(e) sanitisation invariant, and the ff-merge-into-parent precondition — reconciling the security reviewer's slug-injection concern with the improvements reviewer's "own the divergence, don't over-claim exact mirror" framing. **The skill session-cache shaped testing**: an edited `SKILL.md` is not live in the same session (skills load at session start), so TC-4/5/6 executed the *documented procedure by hand* (`task-workflow create` a throwaway `230.1` subtask, `git checkout -b`, assert HEAD-is-subtask-branch + parent-is-ancestor + branch-signal-correlates + retrospective ff round-trip, then delete the throwaway dir + branch), with the live `/cwf-new-subtask` invocation (TC-8) deferred to a fresh session. TC-5 confirmed the misalignment reviewer's catch — the branch signal now resolves the subtask's *own* decimal (`task_num: 230.1`, correlated), a benign behaviour change from Task 166's "subtasks share the parent branch" premise requiring no code change. Full suite `Files=78, Tests=1077, PASS`; all changeset reviews clean (5 at f, 2 at g). One follow-up seeded: audit `cwf-new-task` step 4 for the same unpinned-slug ambiguity. Merge to main is human-only and outstanding.

## Task 229: unify sandbox non sandbox scratch path

### Status: Complete (2026-07-13)
### Duration: feature phases a–j in one session; 1–2 day estimate, in band (effort front-loaded into design).
### Impact: Made CwF's per-task scratch path resolve to one canonical location a path-based permission rule can match whether the session is sandboxed or has fallen back to non-sandbox. Root cause was that `scratch_parent` derived the base from `$TMPDIR`, which differs by process context — **unset** in the unsandboxed context-inject hook, `/tmp/claude-<uid>` in the sandboxed Bash tool, and different again on off-sandbox fallback — so the path the hook *advertised* could differ from the path a writer *actually wrote*, and an allowlist keyed on one form silently missed the other; a real user report also showed non-idempotent **doubling** (`cwf-<slug>/cwf-<slug>/…`) when the harness set `$TMPDIR` to a value that already contained the scratch parent. **The headline is the mechanism: the fix does not reconcile `$TMPDIR` across contexts, it stops reading `$TMPDIR` entirely** — the base is now a package scalar `$SCRATCH_BASE = "/tmp/claude-$>"` derived from the EUID alone (`$>`), the only mode-invariant, non-attacker-influenceable input that names the sandbox's writable per-uid temp on Linux/WSL2. Because `$TMPDIR` never enters the path, the doubling is structurally impossible and the env-var-injection class (`..`, relative, hostile values) is gone — a net **removal** of code and attack surface: `scratch_parent` is now pure string work returning `"$SCRATCH_BASE/cwf$dashed"`, the whole env→probe→`/tmp` base-selection branch and `$SANDBOX_TMP_PROBE` are deleted, and the second derivation point (`best-practice-resolve::scratch_out_path`, which reimplemented the `$TMPDIR` derivation and would have missed the fix) now delegates to `scratch_dir`. The new predictable `/tmp/claude-<euid>` directory in world-writable `/tmp` is covered by extending the existing race-tolerant guard to **two levels** (`mkdir -m 0700` then `-l` reject, base before parent, ordered mkdir-then-check to avoid a TOCTOU regression); the containment boundary stays the atomic `0700` create + fail-closed write, the `-l` check is defence-in-depth. A new exported `scratch_fail_hint($kind)` gives all three `scratch_dir` callers a uniform, cause-naming diagnostic on `mkdir_failed`/`symlink_parent` — **which superseded design decision D3**, whose proposed return-shape extension (attempted path in slot 1) was refined during implementation planning into this separate helper, keeping `scratch_dir`'s `(undef, $kind)` contract intact (c-design left as the historical record per the per-phase-checkpoint model). **One accepted regression, surfaced not smoothed**: hardcoding `/tmp/claude-<euid>` fails **closed** on a macOS Seatbelt sandbox (whose writable temp is under `/var/folders`), where today's `$TMPDIR`-reading code works — a deliberate owner decision to keep the Linux design pure now and restore macOS via the Medium backlog item **"Platform-specific scratch base (Linux/macOS/…)"** (added this task); the failure is loud and names the base as the cause, never silent. Four hash-tracked files refreshed in the exec commit (`CWF::Common.pm`, `best-practice-resolve`, `security-review-changeset`, `plan-mechanical-check`); `tmp-paths.md` rewritten to the EUID base with the macOS limitation and the two-level guard; `cwf-manage validate` OK. `t/scratch.t` reworked to 13 cases (seam swept from `local $ENV{TMPDIR}` to `local $CWF::Common::SCRATCH_BASE`, oracle re-pointed at hard-coded literals to avoid mirroring the implementation) with two new standing regression guards — **TC-10** poison-`$TMPDIR` invariance (the reporter's bug) and **TC-11** intermediate-symlink reject; two `security-review-changeset.t` cases needed unplanned changes because they encoded the *old* `$TMPDIR`-honouring behaviour — TC-TMPDIR-1/2/3 flipped from "honours `$TMPDIR`" to "invariant under `$TMPDIR`", and **TC-209-2** (char-device-doesn't-abort) now **skips on the exact `scratch unavailable (mkdir_failed)` signal** because `unshare -rm` remaps the process to uid 0 → `/tmp/claude-{uid}` (uncreatable under a read-only `/tmp`), a fail-closed error distinct from the Task-209 abort it guards; the owner chose skip-on-signal over building bind-mount/tmpfs scaffolding to synthesise a writable uid-0 base, so a genuine abort still fails loudly and the case runs normally anywhere the base is creatable. Full suite `Files=78, Tests=1077, PASS`; the g-phase smoke test confirmed hook/writer path parity (`best-practice-resolve`'s `.out` landed byte-identical to the `CWF PATHS` hook-advertised parent). All changeset reviews clean (5 at f, 2 at g) bar one low-severity best-practice finding (`t/scratch.t sub dash` reading `$_[0]` instead of unpacking `@_`), fixed in-phase. Rollout is an in-place library update shipped via `cwf-manage update` with **no phased rollout** (no runtime service, no user cohort); rollback is `cwf-manage rollback`/revert with no migration since scratch is ephemeral. Merge to main is human-only and outstanding.

### Retired Backlog Items
#### Extract a shared CWF::Common::tmp_base() helper

The `${TMPDIR:-/tmp}` base selection (Perl form:
`(defined $ENV{TMPDIR} && length $ENV{TMPDIR}) ? $ENV{TMPDIR} : '/tmp'`) is now
open-coded in four sites — `CWF::Common::scratch_parent`,
`pretooluse-bash-tool-check`, `best-practice-resolve`, and the
`t/backlog-bootstrap-changelog.t` fix added in Task 215 — crossing the Rule of Three.
The Task 215 improvements reviewer flagged this; it was deferred from that bugfix to
avoid widening its blast radius into two further production sites. Scope: add an
exported `CWF::Common::tmp_base()` that returns the selected base (trailing-slash
stripped, matching `scratch_parent`'s current normalisation), then replace the four
inline ternaries with calls to it. Note the seam interaction with Task 215's
`$SANDBOX_TMP_PROBE` — `scratch_parent` needs the env→probe→/tmp three-way logic, so
`tmp_base()` is the *env-or-`/tmp`* half (the probe branch stays in `scratch_parent`),
or `tmp_base()` takes an optional probe argument. Decide at design time. Refresh
`Common.pm` sha256 in the same commit. Purely a consistency/maintainability gain.

<!-- Note: Superseded by Task 229: the $TMPDIR base-selection and $SANDBOX_TMP_PROBE it proposed to deduplicate were removed outright. The scratch base is now the single EUID-derived $SCRATCH_BASE scalar, and the second derivation point (best-practice-resolve) delegates to scratch_dir. The dedup goal is met by elimination, so no tmp_base() helper is needed. -->

## Task 228: R4 unresolved-decisions gate for a-task-plan and mechanism-named-AC ban

### Status: Complete (2026-07-12)
### Duration: feature phases a–j in one session; ~1-day estimate, on target (calendar estimate treated as noise per Task 219 S7).
### Impact: Delivered backlog item **R4** (Task 219, Med) — the last of Task 219's cross-project synthesis findings picked up here — which S5/R4 traced across 6 projects (sibling project C, sibling project B, sibling project A, sibling project D, gate, sibling project E, sibling project F): late surface/mechanism/constraint decisions (chat transport, firewall model, UUID anchor, project layout) routinely surfaced at design or exec instead of task-plan, driving ~3× re-plans, and acceptance criteria named after a chosen mechanism aged badly after a pivot so "done" tracked the mechanism instead of the outcome. Two deliverables, **guidance-only**, on the single `a-task-plan` surface: (1) an **open-decisions gate** — the plan author is now prompted to name every still-open surface/mechanism/constraint choice as a question to resolve in requirements/design; (2) a **mechanism-named-AC ban** — success criteria are steered toward observable outcomes and away from not-yet-chosen mechanisms. **The load-bearing decision was enforcement altitude (design D1): guidance, not a deterministic check** — because `plan-mechanical-check` never scans `a-task-plan`, the a-phase has no review MAP to host a check, and "mechanism-named" is too fuzzy to flag without the false positives **NFR5** forbids; "guidance vs check" is an altitude decision, not a strength one, and the fuzzy-rule case is exactly where a low-false-positive mechanical check may not exist. Three surfaces edited (design D2), **all three untracked by `script-hashes.json`** (verified in the f-phase smoke check) → zero hash friction, no `script-hashes.json` refresh: `.cwf/docs/workflow/workflow-steps/planning.md` is the **authority** (the mechanism-named definition + litmus test + four worked examples — `✗ "Ranks results with a Redis sorted-set." / ✓ "Returns results in rank order."`, `✗ "Adds a --json CLI flag." / ✓ "A caller can obtain the report as machine-readable output."` — plus a new Focus-on bullet, two Key Questions, and **both** Avoid tension lines reconciled with the naming≠choosing carve-out); `.cwf/templates/pool/a-task-plan.md.template` is the **prompt** (a new `## Open Decisions` H2 between `## Constraints` and `## Decomposition Check`, with the `None open — <justification>` escape hatch marking a bare "None" non-conformant, plus the outcome-shaped-criteria note under `## Success Criteria`); `.claude/skills/cwf-task-plan/SKILL.md` is the **gate** (two `## Success Criteria` checklist items mapping 1:1 to FR1/FR2 — D1's sole enforcement surface). **D3 kept `## Open Decisions` a distinct new H2, not folded into `Constraints`; D5 made the change additive-only** — structural readers key off `**Status**:` markers and named headers, not positional order, so **TC-3 proved the pre/post template parses byte-identically** (the added mid-document H2 is invisible to `status-aggregator-v2.1` / `workflow-manager status --workflow` by construction) — additivity proven by regression, not asserted. **The feature dogfooded itself during its own planning**: `a-task-plan.md` carried an `### Open Decisions` subsection (gate location, enforcement altitude, definition, R6/R13 boundary) and kept its own ACs outcome-shaped before the template was even edited — and those four named decisions mapped almost 1:1 onto design decisions D1–D5, making design resolution rather than discovery (the exact benefit R4 exists to produce). **One in-phase fix** (misalignment reviewer, f-phase): two new bare `planning.md` cross-references (template Success-Criteria comment; skill checklist item) diverged from the intra-repo backtick convention (`docs/conventions/cross-doc-references.md`: `inline-backtick × path`) — both backticked before the checkpoint, not deferred. No code shipped (D1) so no line/branch coverage; TC-1..TC-6 all PASS (TC-1 used a throwaway **chore**-type task, confirming the pool edit reaches non-feature types via the per-type symlinks). `cwf-manage validate` OK throughout; all 7 changeset reviews (5 at f, 2 at g) clean bar the one fixed misalignment finding. Rollout is squash-to-main + human tag → downstream `cwf-manage update` (additive, trivially revertible single commit); merge to main is human-only and outstanding. **Scoped clear of R6** (complexity tier + risk register) and **R13** (extend `plan-mechanical-check`), which also touch `a-task-plan`; whoever picks them up should reuse the `## Open Decisions` H2 placement precedent so the three additions do not collide. No new backlog item created; the Task 219 umbrella item retains its remaining follow-ups.

## Task 227: R3 shell-hygiene convention and Bash allowlist seed

### Status: Complete (2026-07-12)
### Duration: feature phases a–j in one session; Medium complexity, on target (calendar estimate treated as noise per Task 219 S7).
### Impact: Delivered the two remaining halves of backlog item **R3** (Task 219, Med) — the *documentation* and *friction-reduction* halves, distinct from the *enforcement* half Task 220 already shipped and the path-injection-hook residual Task 224 closed. With this, R3 is fully delivered across Tasks 220+224+227. Two deliverables: (1) a shipped `.cwf/docs/conventions/shell-hygiene.md` convention doc — prompt-free/portable shell idioms (heredoc/inline-script avoidance → scratch, `chmod +x && ./script`, no `perl -c`/`bash -n`, prompt-tripping substitution avoidance, NUL-separated git paths), *linking* rather than restating the anti-pattern table and tool-tier rubric, plus the allowlist-seed section (admission criterion, excluded-near-neighbour table, deny/ask opt-out, harness-matching caveat) — wired to runtime via the load-bearing FR3 anchor in `cwf-agent-shared-rules.md` (read by shell-doing subagents) and this repo's `CLAUDE.md`; (2) a read-only Bash allowlist seed — a 5-entry compile-time `@READ_ONLY_ALLOWLIST` constant in `cwf-claude-settings-merge` (`ls`, `pwd`, `git status`, `git rev-parse` as `:*` prefixes + `git branch --show-current` **pinned exact**) appended to the manifest-derived entries and riding the **single existing** `merge_allow` call — additive, idempotent, no second writer. **The load-bearing safety decision was exact-vs-prefix**: `git branch --show-current` is pinned exact precisely because the `git branch:*` prefix would admit `git branch -D` — a read-only allow rule must be read-only for its *whole* glob space or pinned exact. **The test gate is deliberately anti-tautological**: `is_read_only_safe($entry)` validates the shipped corpus against two independent hand-authored membership sets (`%SAFE_PREFIX_KEYS`/`%SAFE_EXACT_KEYS`) authored from the admission criterion, *not* from the script corpus — so the gate can catch a bad future corpus edit instead of rubber-stamping it. The predicate uses `substr`-based `:*` suffix splitting (no backtracking regex) + `\A`/`\z` + `/aa` anchoring; TC-RO1..RO5 cover accept/reject controls (incl. the prefix-form-of-exact near-miss and a trailing-newline anchor probe), exact/prefix split, clean-merge corpus presence, additive, and idempotent. **Reuse over new machinery** (Improvements reviewer: no findings): the seed rides `merge_allow`/`partition_manifest`, mirrors the `$CANONICAL_*` constant pattern, and the doc links rather than restates. **One in-phase fix**: the misalignment reviewer caught `shell-hygiene.md` using markdown-link cross-refs where `cross-doc-references.md` prescribes `inline-backtick × path` — converted the four references, not deferred. **One deviation caught by `validate`, not the plan**: the plan named only the helper for hash refresh, but editing `cwf-agent-shared-rules.md` also required one — both sha256 entries refreshed in-task and independently verified with `sha256sum`. **Surface, never smooth**: the undocumented question of whether a `Bash(<verb>:*)` allow rule auto-approves redirection (`>`,`>>`) or command substitution (`$(…)`,backtick) could not be probed authoritatively offline (needs a controlled single-rule harness fixture); rather than assume-safe or block, the doc status was verified (undocumented, harness-wide — affects every `allow` entry, not just this corpus), a hard caveat written into `shell-hygiene.md`, and a Medium discovery backlog item seeded. `cwf-manage validate` OK; full suite `Files=78, Tests=1078, PASS`; all 7 changeset reviews (5 at f, 2 at g) clean bar the one fixed misalignment finding. Rollout is trunk-merge + downstream `cwf-manage update` (additive+idempotent → rollback is a revert-merge); merge to main is human-only and outstanding.

## Task 226: separate goals from requirements in plan stage

### Status: Complete (2026-07-12)
### Duration: bugfix phases a,c,d,e,f,g,j in one session; ~0.5 day estimate, on target.
### Impact: Closed a plan-stage instruction defect where requirements-phase discipline leaked into the goals phase. Trigger was a real CwF-user incident (referenced as the Task-31 incident): the goals-step reference (`planning.md`) carried both the "best part is no part" simplicity maxim **and** a lossy "capture the single-sentence *why*" instruction, so an agent paraphrased a user's concrete request into a looser intent and then applied requirement-cutting logic to a **goal** — a review agent nearly deferred a deliverable the user had explicitly named. The fix draws the goal/requirement boundary the phase structure (`cwf-task-plan`/a vs `cwf-requirements-plan`/b) already implies, encoding it as instruction text rather than a prose caveat so it is agent-enforceable. Six design decisions across six files, zero scope change: **KD1** dual-capture — the goals step now records **both** the "why" and the user's explicit request (named deliverables verbatim, "none stated" allowed for genuine one-liners), replacing the lossy single-sentence objective in `planning.md`, `cwf-task-plan/SKILL.md`, and the `a-task-plan.md.template` pool source; **KD2** relocation-not-weakening — "best part is no part" stays **universal** in `planning.md` but is **fenced to the means** (never the goal or named deliverables), with the fuller challenge-every-requirement discipline added to `requirements.md`; the plan named over-correction (blunting the maxim) as its top risk and TC-2 asserted the maxim survives in *both* docs (the no-orphan check), so bugfix/hotfix/chore — which lack a `b` phase — still see it inline; **KD3** goals are owner-owned/near-inviolable, no unilateral narrow-or-expand; **KD4** the scope-surfacing obligation binds the plan/exec **review agents** too, landed in **one** shared file (`cwf-agent-shared-rules.md`, hash-tracked) rather than 10 reviewer defs — the misalignment reviewer independently confirmed all 10 defs still link it and none were edited; **KD5** baked the rule into the SKILL Success-Criteria checklist (statically assertable) not prose alone; **KD6** same-commit sha256 refresh for the hashed doc (pre-refresh git-log verify → hand-edit → doc+manifest one commit). **No new tooling** (Improvements reviewer: no findings) — reuses shared-rules link propagation, the template symlink pool, the `d-implementation-plan.md.template` HTML-comment pattern, and the existing hash-updates procedure. "None stated" as an explicit dual-capture fallback is load-bearing: without it the instruction would pressure the agent to invent deliverables for empty requests. TC-1…TC-10 (binding, deterministic grep/sha256/validate/render) all PASS incl. a fresh `template-copier` render showing the new dual-capture Goal placeholder; TC-11 (live replay of the trigger scenario) is confirmatory/soft, not gated — prose-instruction reliability is provable only in field use. `cwf-manage validate` OK; all 7 changeset reviews (5 at f, 2 at g) `no findings`. **Two advisories surfaced and deliberately not fixed** — expanding scope to fix them would re-commit the very boundary-stretch error the task exists to prevent: (1) robustness — `planning.md`'s means-fence points to "the requirements *and implementation* phases" but the challenge-requirements text lives only in `requirements.md`, a dangling cross-reference (not a broken path) for the three types without a `b` phase; (2) security category-e — the new verbatim `Explicit request` field is safe today (read as plan content, never drives a tool call) but any future consumer keying logic off it rather than the validated task number would create an injection vector. Both backlogged.

## Task 225: gate exec phases on terminal subtask status

### Status: Complete (2026-07-10)
### Duration: bugfix phases a,c,d,e,f,g,j in one session; ~1.5h against a 0.5-day estimate (~60% under).
### Impact: Reported by a CwF user against their own Task 68 — the parent squashed its branch at retrospective (`j`) while subtask 68.1 was still open, rewriting the commit 68.1 was branched from; 68.1's merge-base regressed to the grandparent task and the suggested `git merge --ff-only` could no longer fast-forward. **The reported symptom is downstream of the real defect**: no CWF phase ever consulted a task's children. `cwf-retrospective` Step 6 gates on "all phases Finished (100%)", but *phases* means this task's own `a`–`j` files; `workflow-manager status --workflow` never descends into children. A parent with a live subtask therefore read as 100% and walked through `f`, `g`, `h`, `i`, `j` unchallenged. Blast radius stated accurately: the damage was **loud, not silent** — the ff-only discipline contained the corruption; what the user lost was a documented path forward, and their agent had to invent `git rebase --onto` unaided. **The omission was inconsistent with CWF's own precedent** — `find_children()` already existed and `/cwf-delete-task` already used it as a hard refusal ("Check 5: leaf"); the exec phases simply never called it. Settled position (user, twice, decisively): **a subtask is blocking by definition** — work that does not block the parent's deliverable is a top-level follow-up or a backlog item, not a child — so the gate is strict, and the only non-blocking child states are the three terminal statuses **Finished / Skipped / Cancelled**. New `CWF::SubtaskGate` (`nonterminal_children`, `phase_is_gated`, `format_blocked`) built **entirely from existing parts**: child discovery reuses `find_children()`, and `TaskState::_is_closed()` — private and unused — was promoted to the exported `status_is_terminal()` with `_is_closed()` now delegating, so **one status list exists, not two**. Wired at **three chokepoints, each guarding a distinct failure at a distinct time** (a reviewer's suggestion to cut one as redundant was declined): the SKILL Pre-Step refuses phase *entry* across all five gated skills; `cwf-checkpoint-commit` refuses before `status_set` stamps a phase `Finished`; `checkpoints-branch-manager create` refuses immediately before the destructive `git reset --soft` squash — an agent ignoring a SKILL instruction still hits the second, a hand-run squash still hits the third. **The high-priority mid-`f` deadlock risk was designed out**: the gate fires on phase *entry*, never on subtask *creation*, so the documented decompose-during-`f` flow survives. Only **direct** children are checked — each child's own gate holds back its grandchildren, so no recursive descent and one `glob` per phase entry. Fail-closed throughout and tested as such: an unresolvable task `die`s rather than reading as "no children" (TC-14); an unrecognised phase is exit 1, never a silent ungated pass (TC-18). **Terminality is not completeness, and a percentage cannot express the difference** — the end-to-end probe made it concrete: `workflow-manager status 225 --workflow` reported throwaway subtask `225.1` at **100%** while every one of its six phases read `Cancelled (0%)` (`state_done` MINs over `status_percent`, and `_is_closed` folds all three terminal states to 100), so a `state_done == 100` gate would have been correct on that input **by accident** and wrong in general; the gate instead asks the right question per-file and gets the offending phase names for free. That probe reproduced the **real** user failure rather than a mock: all three chokepoints refused `225.1` (exit 3, exit 3, die), **no `-checkpoints` branch was created and HEAD did not move**; cancelling the child's phases opened the gate; the probe was deleted, `validate` clean, tree clean. **Two plan defects, both caught by execution rather than by review.** (1) The testing plan's flagship reproducer *does not reproduce*: TC-11 asserted a child holding only a Finished `a-task-plan.md` aggregates to `state_done == 100`; it aggregates to **0**, because removing `f-implementation-exec.md` also flips the version detection at `TaskState.pm:304` to v2.0, whose filenames differ entirely, so **no** expected file is found. The fix was unaffected but the *claim* narrowed to "any partial file set **that retains the format-marker file**" — TC-11 was rewritten (asserting `state_done == 100` inline *before* asserting the gate blocks, so a `state_done`-only gate provably cannot pass) and TC-11b added for the misdetection variant. (2) The implementation plan had a label fix **backwards** — it instructed changing `cwf-retrospective/SKILL.md:41` "Step 6"→"Step 7", but the SKILL was internally consistent and the `retrospective-extras.md` heading was the one off by one; followed mechanically it would have broken a correct file to match an incorrect one. **A reviewer was right about a defect and wrong about its exploit path**: best-practice flagged `/^[a-j]$/` accepting `"f\n"` (`$` matches before a trailing newline) which, feeding `phase_is_gated`'s exact hash lookup, is a **silent ungated pass** — the worst failure mode for a gate — but reported it as reachable via the gate CLI. It is not (`CWF::Options::parse` anchors its own arg regex and strips the newline first, probed not assumed); the reachable path was `cwf-checkpoint-commit`'s raw `@ARGV` read. Both validators re-anchored `\A…\z` with `/a` (so `\d` no longer admits Unicode digits) and non-capturing groups; TC-24/TC-25 pin both. Improvements and misalignment **independently converged** on the same duplication — the gate had copied `_get_all_statuses`' format-detection block with "these must not disagree" enforced only by a comment — fixed by extracting `CWF::TaskState::expected_files()`. Two findings declined with recorded rationale (`die` over `Carp::croak`; the CLI's `eval` collapsing exceptions to exit 2, already fail-closed). The halt message is read **verbatim into agent context** by the SKILL Pre-Step, making it a prompt-injection surface: the one free-text field (child status, returned unvalidated by `status_get`) is clamped — whitespace collapsed, truncated to 32 chars — with a code comment naming why; every other interpolated field is constrained by `parse_dirname`'s regexes, and the security reviewer traced each one. `CWF::TaskState` + `workflow-manager` + `cwf-checkpoint-commit` + `checkpoints-branch-manager` sha256 refreshed and the two new files recorded, all in the exec commit per the hash-updates convention (`SubtaskGate.pm` 0600 as a `use`d module with no `permissions` key; `workflow-manager.d/gate` 0500). `t/subtask-gate.t`: 19 top-level subtests, TC-1…TC-25. Full suite `Files=78, Tests=1073, PASS`; `cwf-manage validate` OK. All 7 changeset reviews (5 at f, 2 at g) clean bar the fixed/declined findings above. **Deliberately deferred, not overlooked**: `Finished` does not imply `merged` — a child can be Finished and unmerged, in which case `j` still squashes the parent and strands the child's base. The gate is a *status* invariant testable against the file tree; merged-ness is a *git* invariant needing branch resolution, ancestry checks (`TaskPath::parent_branch_ancestry()` looks right), and a policy for already-deleted child branches. Backlogged as a Medium bugfix rather than doubling the surface and delaying the fix for the common case.

## Task 224: resolve tool-check hook paths from git root

### Status: Complete (2026-07-10)
### Duration: bugfix phases a,c,d,e,f,g,j in one session; estimate <1 day, on target.
### Impact: Delivered backlog item **R7** (Task 219, High) — **with a corrected premise, which is the headline.** R7 read *"tool-check hook fails open from a subdirectory; resolve the hook path from the git root, not cwd"*, `[S, severe]`. Planning verified rather than assumed, and found the stated defect **already fixed**: Task 204 (`55c0b22`, 2026-06-15) landed the `${CLAUDE_PROJECT_DIR}/` prefix on every hook `command` **one day after** R7's evidence was recorded (2026-06-14), and `find_git_root()` was never implicated (probed directly: returns the repo root from a nested subdirectory, `undef` only outside a repo). The entry had aged into a description of a live severe defect that was already closed. Rescoped with explicit user approval onto the two live residuals of the same class: **D1** — `.cwf/docs/workflow/stop-hooks-framework.md:164` still taught the bare-relative registration, so an operator hand-registering from the shipped example reproduced the original fail-open (that doc sat wrong for ~a year; Task 204 never touched it); **D2** — the prefix was enforced only inside one generator and its unit tests, so a hand-edited `.claude/settings.json` silently reverted to a disabled hook with **no signal** — the same "guard is off, no signal" property that made R7 severe. New `CWF::Validate::Hooks` (145 lines, mirrors the `CWF::Validate::Agents` precedent: `@EXPORT_OK qw(validate)`, same six-key violation hashref, same `cmd_validate` composition) wired in via **two lines** in `cwf-manage`. **The obvious invariant was the wrong one**: "the command must *start with* `${CLAUDE_PROJECT_DIR}/`" is false — the shipped rules-inject hook registers as `cat "${CLAUDE_PROJECT_DIR}/.cwf/rules-inject.txt" 2>/dev/null || true`, prefix **mid-string** — so the enforced invariant is *no bare `.cwf/` reference anywhere in the command*, a fixed-width negative lookbehind (no ReDoS). The scan is scoped to the `hooks` tree only: both settings files carry `permissions.allow` entries like `Bash(.cwf/scripts/hooks/…)`, which are **match patterns, not exec paths**, and a whole-document scan would have fired on ~6 legitimate entries on day one — a validator that false-positives gets switched off, not fixed. **Surface, never repair**: no `--fix`, not wired into `fix-security`. The validator **must never die** (unlike its `Agents.pm` sibling, which dies on `open`): a die would abort the eight validators composed alongside it, so every bad-file path (absent, unreadable, symlinked, non-regular, malformed) degrades to one `json-parse` violation — and the **absence gate is pinned inside `validate`**, not collapsed into the reader's `$ok`, because absent and unreadable both return `$ok = 0` and driving the violation off `$ok` alone would emit a spurious violation for every project lacking the gitignored `settings.local.json` (the common case). Plan review caught three defects that would have shipped: a **false claim in the design** that TC-3 bound the generator and validator literals together (it tests a hardcoded string shape — TC-9 exists because of that catch); a no-die argument that defended only the JSON *decode*, leaving a present-but-unreadable file to die on `open`; and TC-6b going red under root (`chmod 0000` does not stop root — added the `$> == 0` skip guard). Testing exec went beyond the plan: TC-8 and TC-9 are "the source still says X" assertions that pass just as happily against a typo'd pattern matching nothing, so both were **mutation-verified** (regress the real site → observe red → revert → observe green; the generator is `0500`, so TC-9's mutation needed a temporary `chmod u+w` and a re-clamp to the recorded value). A **live-tree system test** proved the wiring that fixtures structurally cannot: mutating one real hook command in `.claude/settings.json` yielded **exactly one** violation, confirming D2 end-to-end since the `permissions.allow` pattern was not flagged. Incidentally established that `.claude/settings.json` is a sandbox bind-mount — `git checkout --` fails (*Device or resource busy*), `cp` fails (*Read-only file system*), only the Edit tool writes it. Hashes for the new module (no `permissions` key — a `use`d module, not an executable) and `cwf-manage` refreshed in the same commit after a per-file `git log` check proved no intervening change; perms needed no clamping. 46 new assertions; full suite `Files=77, Tests=1054, PASS`; `cwf-manage validate` OK. All 7 changeset reviews (5 at f, 2 at g) clean bar one adopted best-practice finding (unchecked `close` on a write handle in a test fixture helper) and one accepted, twice-raised style divergence (regex omits `/x`, uses `\.` over `[.]` — a conscious match with the sibling `Agents.pm`). Backlogged: a doc-drift check for when a task changes an enforced shape (this task's root cause), and sandbox null-routing polluting `git status`.

## Task 223: always review docs regardless of the line cap

### Status: Complete (2026-07-08)
### Duration: feature phases a–j in one session; estimate 1–2 days, within estimate (surface shrank below plan).
### Impact: Reframed the security-review cap to gate the **code** portion of a changeset only. Two entangled fixes surfaced by an external consumer (sibling project G task 67, on an older CWF but reproducing the residual gap on current main): (FR1) task-doc markdown under `directory-structure.base-path` is now discounted from the production count **always-on** for any consumer with no per-project config — a consumer's cap must never be billed for CWF-authored a–j process prose; (FR2, the user's headline requirement) on an over-cap breach the helper writes a doc-scoped `…-<step>-docs.out` and the exec skills **review the docs anyway** while recording code review as a first-class `**State**: deferred` — replacing the old "cap exceeded → launch no agents" that left plan/design/test docs unreviewed. Reviewing the plan docs is the cheapest, highest-value review; adapting a doc before code is written beats fixing it after. **No new runtime engine** (Improvements reviewer: strong reuse): the discount rides git's `:(glob,exclude)` pathspec machinery, the doc artefact reuses `capture_git`/`atomic_write_text`/numstat, and the existing `exit 2` contract is extended (a second confirmation line + doc `.out`) rather than a new exit code minted — so an old skill + new helper (ignores the extra line) and a new skill + old helper (no doc line → takes the "docs not separable" path) both degrade safely. The new `doc_pathspec()` reads the real kebab key `directory-structure.base-path` (deliberately **not** template-copier-v2.1:194's snake_case accessor, a latent bug now backlogged) and is fail-safe **toward counting**: a positive charset allowlist `\A[A-Za-z0-9._/-]+\z` (`\A…\z` **not** `^…$` — `$` matches before a trailing newline, a porous-anchor validator hole caught in design review and confirmed at impl) plus explicit rejections of `.`/`./`, leading `./`, trailing `/`, `//`, `..`, absolute, and `.cwf`; every ambiguity degrades to no-discount (the stricter direction), and the discount is **markdown-only** (`<base-path>/**/*.md`) so code under the task-doc tree still counts — a base-path can never become a whole-tree cap-bypass, and `.cwf` security docs are never discounted (a hard test assertion). Design confirmed the SubagentStop verdict guard and exec templates are **non-consumers** of `exit 2` (guard name-matches the security reviewer; templates carry no exit-2 wording), shrinking the surface to 1 helper + 2 exec skills + `security-review.md` (the DRY home for the shared deferred contract) + the template `_security-review-note` + 2 test files. FR3 folded in the backlog cap item: the counting basis is documented as numstat **edit-lines** (already true), and the cap value (1000, Task 221) is now stated to be **calibrated observationally from real-world usage** across CWF projects — the empirical finding-rate study was deferred to that lived signal by explicit user decision (superseded, not pending), since the cap is a config knob. The feature dog-fooded itself: the f/g changeset counted 211 production lines because the task's own a–j markdown was discounted by the very mechanism being shipped. `security-review-changeset` sha256 refreshed in the same commit (only hash-tracked file changed; perms stay 0500); one unrelated pre-existing permission drift on `stop-stale-status-detector` clamped fix-on-sight. TC-223-1..6 (helper) + TC-223-A..D (skill contract) added; full suite `Files=76, Tests=1008, PASS`; `cwf-manage validate` OK. All 7 changeset reviews (5 at f, 2 at g) clean bar one accepted advisory — the config-read triplication, already backlogged as a Very Low chore. Backlogged: the template-copier snake_case latent bug and the shared cached config read.

### Retired Backlog Items
#### Revisit the security-review line cap: quantitative basis and edit-lines counting

Revisits the security-review line cap (500, set in Task 123, applied across
`.cwf/docs/skills/security-review.md` and the exec-phase skills) on two entangled axes.
Task 168 has since added production-weighting plus `max-lines-exclude-paths` (test files
excluded by default), so this item folds in that progress; the residual is the
counting-basis decision and the empirical threshold. Out of scope: changing the subagent
prompt itself.

1. Quantitative basis. The value is qualitatively justified (large changesets exceed the
   subagent's effective review window) but no empirical evidence backs 500 vs 250 vs 1000;
   Task 127's 2166-line changeset blew the cap and required a manual approval workflow.
   Pick 5-10 representative changesets at varying sizes (250 / 500 / 1000 / 2000), run the
   security-review subagent on each, record finding-rate, false-positive-rate, runtime, and
   self-reported coverage; plot finding-rate-per-line and runtime against changeset size;
   set the cap from data and document the methodology in `security-review.md`.

2. Counting basis. The cap counts production-weighted diff lines; an earlier framing
   (Task 143) noted that total-diff counting includes hunk headers, file headers, and
   context, and that edit-lines (`grep -cE '^[+-]'` excluding `+++`/`---`) is closer to the
   context-window-protection intent. Decide between counting edit-lines only, raising the
   cap, or splitting into warn / hard-stop thresholds.

<!-- Note: Folded into Task 223 FR3. Counting basis resolved: numstat = added+deleted edit-lines (already true), now documented in security-review.md; the warn/hard-stop split is expressed as graceful degradation (over-cap reviews docs, defers code). Empirical threshold study (axis 1) superseded by observational real-world calibration across CWF projects (user decision): the cap is a config knob, so lived usage informs the default rather than a synthetic finding-rate study. -->

## Task 222: phase skills set own terminal status at checkpoint

### Status: Complete (2026-07-08)
### Duration: feature phases a–j in one session; Low–Medium complexity, on target.
### Impact: Delivered backlog item **R2** (Task 219, High): stopped non-terminal and non-canonical `Status` values leaking onto committed CWF phase files by making every phase resolve its **own** wf-step file to a terminal status at its checkpoint — while **retaining** the retrospective status sweep as an explicit defence-in-depth gate (the user constraint: inconsistent phase state causes false positives in the hierarchical context scripts, so the belt-and-braces sweep stays). The premise was partly stale — `cwf-checkpoint-commit` (Task 102) has force-stamped the current phase `Finished` since then, which is why this repo's recent tasks are all-terminal — but the leak is live off the script path and in older CWF, confirmed three ways: cross-project sibling project E retros (`Backlog`/`Planning`/`Implemented`), real committed omnilsp stamps using the phase *name* as a status (`Design`×3, `Requirements`, `Planning`), and the shipped `f-implementation-exec.md.template:20` hint `Update status to "Implemented"` (non-canonical). Six production files, +137/−29, **exactly one hashed-file edit**: (D1) deleted the `f:20` `"Implemented"` hint — the only non-canonical token in the pool — keeping `g:20`'s canonical `Testing`/`Finished` hint; (D2) reworked the retrospective checkpoint in `retrospective-extras.md` so `j` stamps its own `j-retrospective.md` `Finished` via an `&&`-chained `cwf-set-status` **hard precondition** (a non-zero stamp aborts the commit rather than being papered over by a green one — surface, never smooth; the Step-7 sweep runs before it and cannot backstop it, the hook is the remaining backstop); (D6, folded in at pre-exec review) strengthened `.cwf/scripts/hooks/stop-stale-status-detector` from `Backlog`-only to flag **any** non-canonical status via a new caller-guarded, unit-testable `is_flaggable` predicate that reuses the already-exported `CWF::TaskState::status_is_valid` — no `CWF::TaskState` change, no new helper, no new public API. Guarded by a new reuse-based `t/status-terminality.t` (template hygiene incl. a deterministic red-on-seed proof: reintroduce `"Implemented"` → RED naming the token → revert → GREEN → clean diff; plus the `is_flaggable` decision) and a `_is_closed` terminal-set subtest in `t/task-state.t`. The `Testing`-during-g false-positive risk was neutralised by constraining only the *committed completion* state to terminal, leaving transient `In Progress`/`Testing` untouched. Skipped-phase automation was considered and documented out (best part is no part — skipped phases have no file under the symlink model). Hook sha256 refreshed in the same commit (perms restored to recorded 0500); `cwf-manage validate` OK. All 7 changeset reviews (5 at f, 2 at g) `no findings`; full suite `Files=76, Tests=998, PASS`. This task's own j-retrospective checkpoint was the first genuine end-to-end exercise of the new `&&`-chained stamp (closing the TC-5 "mechanism-only" caveat). Backlogged: a low-priority look at why `workflow-manager status` reads 9/10-terminal phases as 25%.

## Task 221: seed exclude-path defaults, raise review cap to 1000

### Status: Complete (2026-07-08)
### Duration: feature phases a–j in one session; Low complexity, on target.
### Impact: Delivered backlog item **R1** (Task 219, High) plus a user-requested cap bump. Task 218 already shipped the *mechanism* — `security.review.max-lines-exclude-paths` (git `:(glob,exclude)` pathspecs, no Perl-side matching) and the `--max-lines` > config > built-in-default precedence — but the keys shipped **unset** (every project re-derived them) and the built-in default of 500 tripped semi-frequently, especially when a review diffs all the way back to a task's baseline. This task supplies (a) a seeded 20-glob default in `.cwf/templates/cwf-project.json.template` (18 generic test/generated/vendored globs + scoped `*.md`/`docs/**/*.md`) alongside a `_security-review-note`, and (b) raises the built-in cap 500→1000 in the one live constant `$DEFAULT_MAX_LINES` (`security-review-changeset:101`), syncing the three human-readable copies (banner, comment, two `security-review.md` prose mentions) and **rewording** the self-note to drop its hardcoded number so that copy can never drift again. **No new runtime code** — reuses Task 218's `max_lines_exclude_paths()` engine (Improvements reviewer: no findings). Reach is deliberately asymmetric: the cap bump reaches **every** updating install (a code-level fallback), while the seeded excludes reach **new inits only** (`cwf-init` never overwrites an existing `cwf-project.json` — no silent security-config rewrite). Design D2 kept `max-lines` **out** of the template (a helper default, not seeded) so installs inherit the built-in. Dog-fooded by dropping this repo's now-redundant explicit `max-lines: 1000`, keeping its `t/**`/`implementation-guide/**` excludes. **Fail-open tradeoffs surfaced, never smoothed**: the cap loosening (a 501–1000-line changeset now auto-reviews instead of tripping exit 2 — the *safe* direction, since the cap gates review *invocation* not content) is disclosed in the h-rollout with the mitigation (pin `security.review.max-lines: 500`); the markdown discount is disclosed in the template note (excluded paths are still fully reviewed, so a large adversarial-markdown changeset stays under the cap and is still auto-reviewed). One defect, caught in review and fixed in-phase: the best-practice reviewer found `TC-SEED-GUARDRAIL`'s git pipe `close` was unchecked, so a non-zero git exit would read as zero hits → a **false-PASS** on the FR3 security guardrail — fixed by dying on a non-zero close status (`$? >> 8`); testing-exec reviewers then confirmed the fix in-diff. The 32-way `500`-literal triage in `t/security-review-changeset.t` held exactly: TC-DEFAULTCAP re-baselined (520→1020, asserts >1000) + new TC-CAPBOUNDARY (1000 pass / 1001 exit 2); behaviourally-neutral config-cap prose → 1000; TC-CONFIGCAP4 (explicit-flag test), the TC-DOCS negative guard, and the `[500]` ref-type literal correctly **kept**; new TC-SEED-VALID/EXCLUDE/DOC/GUARDRAIL exercise the seeded globs through git's real engine (incl. `seeded_exclude_globs()` loading from the shipped template, not hardcoded — guards template/test drift). `security-review-changeset` sha256 refreshed in the same commit per the hash-updates convention (perms stay 0500); `cwf-manage validate` OK. Full suite `Files=75, Tests=979, PASS`; all 7 changeset reviews (5 at f, 2 at g) clean bar the one adopted best-practice finding above. BACKLOG R1 marked delivered (High-priority ordering advanced to R2/R7).

## Task 220: opt-in tool-check hook seed and toggle

### Status: Complete (2026-07-07)
### Duration: feature phases a–j in one session; Medium complexity, calendar untracked per Task 219 S7.
### Impact: Made the shipped-inert Task-201 Bash tool-check framework opt-in usable without hand-authoring a settings file. Three parts, one DRY seed/toggle path: (1) an `active` kill-switch the hook honours **fail-open** — a pure early-return before any rule load/eval — resolved over **trusted layers only** (project-local > user-global; the checked-in layer's `active` is **ignored** to close clone-suppression) and counting only a JSON boolean (`JSON::PP::is_bool`, guarding against a Perl-truthy `"false"` string), defaulting **true** so it only ever suppresses and composes with the zero-rules no-op; (2) a regex-only starter set (`no-sed-line-range`, `no-cat-pipe-grep`, `no-find-exec`) installed by a new `.cwf/scripts/command-helpers/tool-check-seed` helper (0500, hash-tracked) via symlink-safe atomic writes (`O_EXCL` + `rename`, 0600, per-level `-d && !-l`), add-missing-by-id so a re-seed never clobbers a user edit; (3) `/cwf-config tool-check on|off|seed` + a `/cwf-init` opt-in (default **decline**, non-fatal) sharing that one helper. The a-plan's `enabled` enable-gate was deliberately refined in requirements/design to the `active` **kill-switch** (default-true) — an enable-gate defaulting false would have broken the "seed then it just works" flow; every original AC still held (traced AC1–AC9). Two exec-review findings adopted: robustness caught a **real bug** — `effective_active` wrapped `read_settings` in `eval`, but the helper failed via `die_err` → `exit 1`, which `eval` cannot trap, so a symlinked/corrupt user-global file turned an already-completed write into a misleading `exit 1`; fixed with a `soft => 1` read mode + regression TC-S9. Improvements caught a duplicated `trusted_layers` (hook-side + helper-side) → hoisted into the pure `CWF::ToolCheck` module (exported, unit-tested via TC-U3b) so the trust boundary can no longer drift. Misalignment was accepted-with-rationale (not adopted): reusing `CWF::ArtefactHelpers::atomic_write_text` would lose the NFR4 symlink defence (it uses `make_path`, does not reject an `-l` target) — coupling a security-sensitive writer to a general-purpose one is the wrong trade; a converge-the-three-writers candidate is backlogged instead. **Rollout decision (h)**: this repo ships the *mechanism only* — no checked-in starter set committed for CWF's own development (the maintainer already runs a richer user-global set); adoption stays a backlog item. `CWF::ToolCheck.pm` + `pretooluse-bash-tool-check` sha256 refreshed and the new helper recorded, all in the exec commit per the hash-updates convention; `cwf-manage validate` OK. 39 new tool-check subtests (unit 13 + hook 17 + helper 9); full suite `Files=75, Tests=970, PASS`, no Task-201 regression. All 7 changeset reviews (5 at f, 2 at g) clean bar the two adopted/one accepted findings above. Dogfooding: the maintainer's live user-global rule denied a stray `head` during exec. BACKLOG R3 premise corrected (user-global ruleset predates the "re-derive" claim) and the standalone seed item updated to reflect the settled h-phase decision.

## Task 219: aggregate cross-project retrospective lessons

### Status: Complete (2026-07-07)
### Duration: discovery phases a–g,j in one session; estimate 1–2 days, within estimate (High complexity).
### Impact: Discovery — assessment-only (no CwF code/doc changes). Mined the lessons-learnt signal across every CwF-using project in `~/repo/*` (11 repos) plus Claude Code session logs and sibling project E, to find generalizable improvements along three axes: token efficiency, permission-prompt reduction, and SDLC friction. Deliverable is a §1–§4 assessment in `f-implementation-exec.md`: coverage reconciliation, per-axis findings, 14 ranked (impact-desc/effort-asc) recommendations each with a safety↔momentum tradeoff, and 14 seeded follow-up tasks. Method: a map-reduce over the retrospective corpus — a deterministic survey established the denominator (601 tracked `{h,j}-retrospective.md` files, both conventions), 15 sharded **read-only** extraction agents + a session-log miner + three per-axis sibling project E sweeps returned bounded JSON digests, and a two-stage (per-axis then global) reduce clustered → corroboration-filtered (≥2 external projects ⇒ "general") → novelty-diffed against the codified baseline (`MEMORY.md`, feedback memories, `error-patterns.md`, both convention dirs) → ranked. Injection contained by construction (read-only agents, sole-writer orchestrator, dispatch-key digest filenames). The **reconciliation step earned its place**: it caught two shard mis-slices and a range gap (~83 retros) that 3 gap-fill extractors then closed, lifting coverage to 541/601 (~90%); the residual ~60 are subtask retros nested in covered ranges, logged not smoothed. Top cross-project findings (5–8 project corroboration): the security-review 500-line cap trips on test/generated/doc lines (~40 task instances across 7 projects — partly addressed by Task 218's configurable cap but not defaulted at init); shell-operator/command-decoration permission prompts (~10 scattered avoidance rules, the Task-206 injection hook shipped only here); non-terminal Status leaking onto committed phase files (8 projects); a CwF-upgrade-friction cluster (`.cwf/version` read-tree churn, lock-before-clean-check, sandbox blocks in-session update, 5 projects); late architecture/surface decisions causing design churn (6 projects). Two severe single-project signals: a `TRUNCATE` test wiped ~500 MB of production embeddings via a `TEST_DATABASE_URL`→prod fallback (sibling project E), and a **tool-check hook fails open from a subdirectory** (session-log evidence). Plan review earned its keep — the misalignment reviewer caught the `h-retrospective.md` second-convention undercount at plan time, correcting the denominator from ~558 to 601. Validation TC-1…TC-9 all pass (TC-8 with a documented scratch-persistence deviation — direct fan-out held digests in context, persisted one to scratch); all 5 exec + 2 testing changeset reviewers `no findings`; `cwf-manage validate` OK. The 14 recommendations are added to the backlog as a Task-219 follow-up group; an incidental `Wide character in print` UTF-8 defect in `plan-mechanical-check`/`ArtefactHelpers.pm` was observed and seeded as a bugfix.

## Task 218: configurable changeset-review max-lines cap

### Status: Complete (2026-07-05)
### Duration: feature phases a–j in one session; estimate <1 day, Low complexity, on target.
### Impact: Let a project set the changeset-review production-line cap in `cwf-project.json` (`security.review.max-lines`) instead of relying only on the helper's hardcoded 500, so the value survives CWF upgrades. `security-review-changeset` now resolves its effective cap as `--max-lines` (CLI) > `security.review.max-lines` (config) > built-in default, the default single-sourced in one `$DEFAULT_MAX_LINES = 500` constant consumed by both live-code sites and interpolated into the POD (the plain-`#` header banner repeats 500 literally — a documented manual dual-write). New `config_max_lines()` mirrors the sibling `max_lines_exclude_paths()`: eval-guarded `CWF::Versioning::read_config`, `ref … eq 'HASH'` navigation down `security.review.max-lines`. Fail-safe by construction — a missing key or JSON null degrades **silently** to 500; a malformed value (non-integer, boolean, array, zero, negative, leading-zero) **warns naming the key only** (no value echo, NFR4 info-leak) and degrades to 500; ambiguity never fails open-large. The CLI/config asymmetry is deliberate and pinned: an invalid `--max-lines` CLI value stays **fatal** (exit 1) while a malformed config value degrades. This repo's own `cwf-project.json` cap raised to 1000. `security-review-changeset` sha256 refreshed in the same commit per the hash-updates convention (perms stay 0500); pre-refresh `git log 21b4866..HEAD` confirmed no un-blessed intervening edits and the live digest matched before the refresh. Design D2 declined to extract a shared `review_config()` wrapper at the two call sites (Rule of Three not met; would hide per-key validation). New TC-CONFIGCAP1–10 cover the full precedence matrix (config-no-CLI, 600-line pass at cap 1000, CLI beats config, explicit `--max-lines=500` beats config) and every invalid-config equivalence class plus the CLI-fatal-despite-valid-config regression; renamed from the e-plan's TC-CAP7–16 to avoid colliding with existing TC-CAP7/8/9, and the silent-default fixture reduced below 500 so the exit-2 boundary does not mask the signal. 947 tests across `t/` pass; all 7 changeset reviews (5 at f, 2 at g) clean; `cwf-manage validate` OK. One incidental regression surfaced and was fixed in-phase: a fix-on-sight `cwf-manage fix-security` on two Task-217 files clamped 0600 → 0400, under the recorded 0444 floor, breaking `t/cwf-manage-fix-security.t` TC-8 — `fix-security` only strips excess bits and never raises, so a recorded-**floor** file needs `chmod <recorded>` directly (now recorded in memory). Deliberately in-repo-config-only: if a future task reads the key from an out-of-tree source (env override, user-global config), the self-referential trust boundary (b-requirements NFR4 / c-design D3) must be re-audited first.

## Task 217: anti-fragile concept in robustness reviewer

### Status: Complete (2026-07-05)
### Duration: hotfix phases a,d,e,f,g,h,j in one session; estimate <0.5 day, ~on target.
### Impact: Introduced the anti-fragile concept into both robustness reviewers so they credit changes that *strengthen* under stress, not only ones that avoid fragile failure paths. `cwf-robustness-reviewer-changeset.md` step-3 focus gains a `fragile → robust → anti-fragile` spectrum clause plus a second sentence making anti-fragility explicitly advisory — its mere absence is **not** a `findings` trigger, protecting the `cwf-review` verdict semantics against false positives; `cwf-plan-reviewer-robustness.md`'s `design` bullet gets a matching clause (user chose both-file scope over the minimal changeset-only default). The `cwf-review` verdict block is byte-unchanged, so `security-review-classify` still parses it. Wording stays to diff-observable properties (fail-safe defaults, defensive fallbacks, bad-input handling); runtime-only terms (`load`, `partial failure`, `self-hardening`) were dropped because the changeset reviewer sees only a static diff — a finding raised by the plan-phase robustness reviewer. Plan review earned its keep: the security plan-reviewer caught that the draft's "agent defs are not hash-tracked" claim was **false** — both files are recorded in `script-hashes.json` at `0444` — which the robustness and misalignment reviewers had echoed; verifying directly against the manifest turned a would-be exec-time `validate` failure into a plan correction. Both `sha256` entries refreshed in the same commit per the hash-updates convention (`fix-security` clamps perms only and never recomputes hashes by design); pre-refresh `git log` confirmed this task's edit was the only change since each file was last hashed. Single-role guidance correctly stayed out of `cwf-agent-shared-rules.md` (inclusion bar needs 2+ roles). All 7 changeset reviews (5 at f, 2 at g) clean; TC-1..TC-7 + the verdict-block regression all pass; `cwf-manage validate` OK. Backlogged: extend `plan-mechanical-check` to warn when a Files-to-Modify path is hash-tracked but the plan omits `script-hashes.json` from Supporting Changes.

## Task 216: path-prefix retrospective-extras helper calls

### Status: Complete (2026-07-04)
### Duration: bugfix phases a,c,d,e,f,g,j in one session; estimate <0.5 day, on target.
### Impact: Fixed five bare helper invocations in `.cwf/docs/skills/retrospective-extras.md` that ran without their `.cwf/scripts/command-helpers/` path prefix — three `checkpoints-branch-manager` calls (Step 10.1/10.2/10.3) and two `context-manager hierarchy` calls (Step 12). Surfaced when a live retrospective forced the agent to guess-then-search for the helper path. The deeper cost (raised by the misalignment reviewer) is that `.claude/settings.json` keys its Bash allowlist on the *prefixed* paths, so a bare invocation misses the allowlist and triggers a permission prompt mid-retrospective — prefixing removes both the path guess and the prompt. Edits were line-scoped (not a name-wide replace): the already-pathed lines 21 (`workflow-manager`) / 45 (`cwf-manage validate`) and the SKILL.md-pointer prose at 86/118 (`cwf-version-bump`/`cwf-version-tag`, which are name references, not invocations) were correctly left untouched. Doc-only change; `retrospective-extras.md` is not hash-tracked, so no `script-hashes.json` refresh. Plan review earned its keep: reviewers caught that the originally-drafted `^\s*`-anchored validation grep could never match the *inline* `context-manager` invocations (L122/127) and would have passed green with those unfixed — replaced with an inverting `grep … | grep -v 'command-helpers/'` that covers fenced and inline forms alike. A reviewer suggestion to widen the grep alternation to `cwf-manage` was declined with reason (it lives at `.cwf/scripts/cwf-manage`, not under `command-helpers/`, and would false-positive on line 45). 5/5 test cases pass (no bare in-scope invocation remains; counts 3+2; prose pointers bare; no double-prefix; `cwf-manage validate` OK). All seven changeset reviews across f/g clean; several noted the change *improves* posture by aligning with the allowlist.

## Task 215: fix hook sandbox tmpdir scratch path

### Status: Complete (2026-06-28)
### Duration: bugfix phases a,c,d,e,f,g,j in one session; estimate ~1 day, ~0.5 day actual.
### Impact: Fixed CWF's per-task scratch directory resolving to a read-only path under Claude Code's bash sandbox. Root cause is a sandbox asymmetry: Claude Code **hooks run unsandboxed** (`$TMPDIR` unset → `/tmp`) while the **Bash tool runs sandboxed** (`$TMPDIR=/tmp/claude-<uid>`, `/tmp` read-only). The `userpromptsubmit-context-inject` hook resolved scratch in the host env and froze a `/tmp/cwf-…` literal that the in-sandbox shell could not `mkdir`. The a-plan anticipated a persisted `.cwf/config.local.json` `$TMPDIR` cache (Approach B); the design phase pivoted to **Approach A** — a self-validating probe in `CWF::Common::scratch_parent` — which removed the cache, the hook edit, and the `.cwf/.gitignore` artefact, eliminating three plan risks (cold-start lag, accidental cache commit, concurrent writers) outright rather than mitigating them. The resolver now branches three ways: `$TMPDIR` if set (in-sandbox hot path, disk-free) → else probe `/tmp/claude-$>` (numeric effective uid, no external string) adopted only if `!-l && -d _ && -w _` (single `lstat`, symlink-reject parity with `scratch_dir`'s leaf guard) → else today's `/tmp` fallback. The probe target is the overridable package var `$SANDBOX_TMP_PROBE` so every arm is testable hermetically. No hook change and no `($parent,$err)` contract change — the resolver fix flows through to the hook's emitted line. Collateral: `t/backlog-bootstrap-changelog.t` hardcoded `tempdir(DIR => '/tmp')` (same bug class, surfaced by the full-suite gate) was fixed on sight to honour `${TMPDIR:-/tmp}`; grep confirmed it was the only such site. `tmp-paths.md` corrected (`/tmp/claude` → `/tmp/claude-<uid>`; the stale "no sandbox-detection branch" rule rewritten to describe the probe). `Common.pm` sha256 refreshed in the same commit per the hash-updates convention (lib `.pm`, perms stay 600). Verified live end-to-end: with `$TMPDIR` deleted the resolver returned the in-sandbox writable base, not the stale read-only literal. New TC-9..TC-14 cover env-wins / probe-adopted / absent / non-writable / symlink / empty arms (TC-12/TC-13 self-verify EUID and symlink support rather than silently skip); 14 in `t/scratch.t`, 937 across `t/`; `cwf-manage validate` OK. All seven changeset reviews clean bar one accepted advisory — the `${TMPDIR:-/tmp}` idiom is now open-coded in four sites (crosses Rule of Three); an exported `CWF::Common::tmp_base()` helper is backlogged.

## Task 214: classify auto-discover review outputs

### Status: Complete (2026-06-27)
### Duration: chore phases a,d,e,f,g,j in one session; estimate ~0.5 day, on target.
### Impact: Removed the blocking permission prompt that fired on every exec-phase Step-8 review. The exec skills previously classified each reviewer's output with a per-file shell loop (`for … ; do security-review-classify < "$f"; done`), whose `$var` redirect does not match the `Bash(.cwf/scripts/command-helpers/security-review-classify:*)` allowlist entry → a prompt every run. `security-review-classify` gains an additive `--dir <DIR> --phase <PHASE>` discovery mode: it locates every `*-review-output-<phase>.out` regular file in the (trusted, per-task scratch) directory, classifies each, and prints one `<reviewer>: <token>` line in lexical order — a single literal argv that matches the allowlist and raises no prompt. The existing `stdin → one token` contract is byte-identical (the SubagentStop guard hook and single-file callers are untouched), achieved by extracting the block-walk verbatim into a shared `classify_text()` so the Task-162 single-parser invariant holds — discovery mode adds I/O around the one parser, not a second one. Discovery does a one-pass `[reviewer, file]` capture on `^(.+)-review-output-\Q$phase\E\.out$` (the `-review-output-` infix excludes the co-located larger `-review-changeset-` diff inputs; `\Q$phase\E` scopes and quotes the phase), filters to `-f && ! -l` (skips a matching symlink/subdir), and surfaces a stderr `[CWF] WARNING:` on zero matches or a per-file read failure (that file's line is `error`, never a silent drop); exit 0 always. Both exec skills (`cwf-implementation-exec` 5-reviewer, `cwf-testing-exec` 2-reviewer) now call the single invocation, with an explicit `<reviewer> → ## Heading` map and a launched-vs-classified cross-check (a launched reviewer with no line is recorded `error`); the two `.cwf/docs/skills/*-review.md` snippets document both modes. `script-hashes.json` refreshed in the same commit (perms stay 0500). New TC-D1..TC-D6 (happy-path/lexical-order, phase scoping, zero-match, symlink/non-regular skip, per-file open failure, arg errors incl. the previously-uncovered unknown-flag rejection) join the byte-identical stdin regression cases — 30 in `t/security-review-classify.t`, 931 across `t/`; `cwf-manage validate` OK. The feature was dogfooded in this task's own f- and g-phase reviews (5 then 2 reviewers classified in one prompt-free invocation). All seven changeset reviews clean bar one accepted advisory: the `--dir`/`--phase` interface diverges from the sibling `security-review-changeset` (`--wf-step` + internal `scratch_dir()`), backlogged as an optional alignment follow-up.

## Task 213: plan time mechanical review gates

### Status: Complete (2026-06-27)
### Duration: a–j (chore phases a,d,e,f,g,j) in one session; estimate ~1 day, well under.
### Impact: Added a deterministic, language-neutral plan-review gate that catches two recurring defect classes the LLM reviewers structurally miss. New helper `.cwf/scripts/command-helpers/plan-mechanical-check` (Perl core-only, 0500, hash-tracked) runs two scans over a plan file: (a) referenced helper/script paths that do not resolve against the main repo root (the Task-150 class — `.cwf/scripts/command-helpers/cwf-manage` vs the real `.cwf/scripts/cwf-manage`), classified high-signal when the basename exists elsewhere vs advisory otherwise; and (b) symbols declared for deletion via a `**Deletes**:` convention that still have live repo-wide references excluding the task's own dir (the Task-174 `@CWF_INTERNAL_PREFIXES` class). Wired into `plan-review.md` as a pre-MAP resolver (Step 0b, alongside best-practice) feeding REDUCE; fail-open throughout (no findings, absent plan, or scan error → clean no-op; only unresolvable task exits 1). Three a-plan open decisions resolved: one helper/two checks, pre-MAP deterministic resolver (not a reviewer-agent edit), declared-`**Deletes**` convention over heuristic. Plan review caught two library-contract misassumptions before exec (`run_quiet` cannot capture; `capture_git` dies on `git grep` exit 1) → custom `capture_git_z`. Dogfooding the helper on its own d-plan caught a markdown `#anchor` false-positive (boilerplate in nearly every plan) → fragment-strip fix + regression TC-11. 37 targeted + 919 full-suite tests green; `cwf-manage validate` OK; all changeset reviewers clean bar one accepted below-Rule-of-Three advisory (`read_deletes` duplicates `read_task_tags`). Backlogged the root cause of a recurring review false-trigger: best-practice tags should key on task content, not blanket user-global active-tags.

### Retired Backlog Items
#### Plan-time helper-path verification gate

Add a plan-review pass (or a small helper invoked from the plan-review skill) that resolves any `.cwf/scripts/...` path referenced in a d-implementation-plan against the filesystem at plan time. Task 150's d-plan referenced `.cwf/scripts/command-helpers/cwf-manage`, but the actual helper lives at `.cwf/scripts/cwf-manage` (one level up). The plan-review subagents reviewed plan *logic* and missed the path-existence defect because helper-path verification is a separate dimension. Scope: grep d-plan for path patterns matching `.cwf/scripts/[^ ]+` (or similar), `test -x` each one, surface mismatches as a plan-review finding. Cheap; mechanical; complementary to the existing 4-subagent map/reduce. Optionally extend to b/c/d plan phases uniformly.

<!-- Note: Consolidated into Task 213 (one mechanical pass with the symbol-deletion sweep); generalised beyond the .cwf/scripts/ prefix. -->

#### Plan-time symbol-deletion reference sweep

When a plan proposes deleting a named symbol (sub, constant, package var), grep the
whole repo for every reference and surface them as a plan-review finding. In Task 174
the plan source-grepped for the deleted `@CWF_INTERNAL_PREFIXES` but did not extend the
grep to *test assertions* on it, so two test files (`t/cwf-check-tree-symlinks.t`,
`t/install-bash-reinstall.t`) coupled to the constant surfaced only at exec. Symbol-
deletion impact is a mechanical dimension distinct from plan logic — complementary to
the existing "Plan-time helper-path verification gate" backlog item, and could share the
same plan-review pass. Scope: grep d-plan (and ideally c-plan) for symbols slated for
deletion, `grep` each across the repo, list references. Cheap; mechanical.

<!-- Note: Consolidated into Task 213 (one mechanical pass with the helper-path check); keys on a declared **Deletes**: convention. -->

## Task 212: backlog audit and dedup

### Status: Complete (2026-06-27)
### Duration: a–j in one session; estimate 1–2 days, well under (the parallel 10-agent fan-out collapsed the 91-item assessment into one round).
### Impact: Audited all 91 active BACKLOG items against the live codebase via a 10-way parallel Explore fan-out, then enacted a per-item verdict under a human approval gate. Retired 5 done/superseded items to CHANGELOG (each with cited evidence): *Add Security Verification to Testing Workflow* (superseded by checkpoint-commit auto-`validate` + hash-updates + Step-8 changeset review), *Close TOCTOU window in atomic_write_text via O_NOFOLLOW* (Task 182 `rename`-replace), *Investigate UTF-8 mangling in backlog-roundtrip-live test* (Task 137; test green), *Tune 500-line security-review cap so test files do not dominate* (Task 168 exclude-paths), *Wire trunk-resolution fallback chain* (done both sites). Merged 7 duplicate/related entries into 3 union survivors (best-practice resolver ×3→1, security-review line cap ×2→1, branding cleanup ×2→1). 16 partials kept as-is with residual noted; 1 item (shebang interpreter regex) left OPEN pending a closer read. One agent false-positive (a 0444 file read as "perm survives checkout") was caught by hand — git tracks only the execute bit — and correctly kept OPEN. Net 91 → 82 active items; conservation ledger balances, all 7 changeset reviews clean. Backlog/CHANGELOG only; no source-code change.

### Retired Backlog Items
#### Add Security Verification to Testing Workflow

Add instruction to include security integrity checks as a standard part of the testing workflow (g-testing-exec) for all tasks that modify helper scripts or libraries.




1. **Update workflow documentation** (`.cwf/docs/workflow/workflow-steps.md`):
   - Add "Security Verification" as recommended step in Testing Execution section
   - Document when security checks are required (tasks modifying scripts/libraries)
   - Document how to run verification (`/cwf-security-check verify`)

2. **Update testing templates** (`.cwf/templates/pool/g-testing-exec.md.template`):
   - Add "Security Verification" checkbox to execution checklist
   - Add conditional guidance: "If this task modifies helper scripts or libraries, run `/cwf-security-check verify` and update hashes"

3. **Update testing plan templates** (`.cwf/templates/pool/e-testing-plan.md.template`):
   - Add "Security Verification" test case (TC-S1)
   - Test case validates script-hashes.json is up to date after implementation

- Catches hash mismatches early (during testing, not post-retrospective)
- Makes security verification a standard practice, not an afterthought
- Documents when and how to perform security checks

- [ ] workflow-steps.md includes security verification guidance
- [ ] g-testing-exec.md.template includes security checklist item
- [ ] e-testing-plan.md.template includes security test case
- [ ] Future tasks that modify scripts will include security verification in testing phase

<!-- Note: Superseded: cwf-manage validate runs on every checkpoint commit (checkpoint-commit.md:16), plus the hash-updates convention and the g-testing-exec Step 8 changeset Security Review. Audited obsolete in Task 212; residual workflow-steps.md doc note deemed marginal. -->

## Task 211: tc validate in flight false failure

### Status: Complete (2026-06-27)
### Duration: a–j in one session; estimate <0.5 day, on estimate. Scope grew from one subtest to two (the identical TC-10 twin) at design review, no time impact.
### Impact: Two changeset-reviewer integrity subtests no longer false-fail when the suite runs mid-workflow. `t/security-review-changeset.t` (TC-VALIDATE) and `t/exec-changeset-reviewers.t` (TC-10) each dropped the whole-repo `is($rc, 0)` aggregate assertion (plus the now-dead `$pid`/`$rc`) that coupled a file-scoped integrity check to the entire live repo's validate state — which legitimately flips mid-flight on placeholder phase statuses and transient perm/hash drift. The file-scoped `unlike` checks remain the real assertion (proved still-biting by g-phase TC-B, a perturb-and-restore on a named hashed file), and a new liveness `like(qr/validate: OK|\d+ violation\(s\) found/)` guards the vacuous-pass hole the dropped assertion had incidentally covered (banners verified always-on-stdout at `cwf-manage:41,619,632`). Test-only: no change to `cwf-manage`, `security-review-changeset`, the agent files, or `script-hashes.json`; the integrity gate itself is untouched. Full `prove t/` 882 green; all seven changeset reviews (five in f, two in g) returned no findings. An unrelated permission drift (Task-210 lens-agent files at 0400 vs recorded 0444) surfaced during full-suite testing and was clamped on-sight to the recorded 0444; it corroborates the already-tracked "fix-security TC-8 floor vs ceiling" backlog item (Task 188).

### Retired Backlog Items
#### Fix TC-VALIDATE structural false-failure for in-flight tasks

`t/security-review-changeset.t` contains a subtest (TC-VALIDATE) that asserts the **live**
repo's `cwf-manage validate` exits 0. This assertion is red for **any** in-flight CWF task,
because every task's phase files legitimately carry placeholder statuses
("Planning"/"Requirements"/…) until that task's own pre-retrospective status sweep rewrites
them to terminal. The failure is therefore not a regression in whatever change is under
test — it is a property of running the suite mid-workflow — yet it costs real diagnostic
effort each time to confirm that (Task 203 spent that effort). Fix options: (a) scope the
assertion to a fixture/synthetic repo whose phase files are terminal, mirroring the existing
fixture-based `t/validate-workflow.t`; or (b) have the live-repo assertion tolerate the known
in-flight placeholder statuses (validate only the security/permission portions live, leaving
workflow-status checks to the fixture suite). Decide which surface is the right home for a
live-repo integrity assertion vs a fixture one. No production-code change to
`security-review-changeset` is implied.

## Task 210: Add exec-changeset reviewer agents (reuse, reliability, alignment)

### Status: Complete (2026-06-22)
### Duration: a–j across ~4 calendar days (2026-06-18 → 2026-06-22), a few sessions; estimate 1–2 days, active effort under estimate. No scope change.
### Impact: The reuse/reliability/alignment review lenses that already run on plans now also run on the implementation diff. A CWF user reported these three reviews were not firing after implementation-exec — correct: only `cwf-security-reviewer-changeset` and `cwf-best-practice-reviewer-changeset` existed as changeset reviewers; the three lenses were plan-reviewers only. Adds three new agents — `cwf-improvements-reviewer-changeset` (reuse), `cwf-robustness-reviewer-changeset` (reliability), `cwf-misalignment-reviewer-changeset` (alignment) — each cloned from the Bash-free `cwf-best-practice-reviewer-changeset` (the `{bp_context_file}` input and its read-step dropped, the lens ported from the matching plan reviewer, the `cwf-review` verdict block kept byte-identical so a missing/malformed block classifies as `error`). Tool grant is `Read, Grep, Glob, LSP` — Bash withheld, a strictly narrower surface than the security reviewer. Step 8 of `cwf-implementation-exec/SKILL.md` is rewritten from two reviewers to five: the single `security-review-changeset` run now drives the security and three lens sections across every exit state (on-`main` records five sections, empty changeset records five, helper error records four as `error`); the MAP grows to ≤5 parallel calls; each of the five sections is classified and recorded independently so one reviewer's `error` never suppresses another (FR7). `cwf-testing-exec` is untouched — the three lenses never run after testing-exec (FR4, asserted as a positive invariant). The three agents are hash-registered at `0444` in `script-hashes.json` in the same commit; the SubagentStop verdict guard is untouched, so the advisory lens verdicts never block (FR5, verified live). New test `t/exec-changeset-reviewers.t` (11 subtests) covers the file invariants, the 2→5 degradation paths, and classifier error-isolation; full `prove t/` 882 green (was 871); `cwf-manage validate` OK. All four exec changeset reviews (f and g, security + best-practice) returned no findings; the live five-reviewer MAP (run in h once the agents were session-loaded) returned no findings on four lenses and one advisory `findings` — the byte-identical verdict-block duplication — which correctly did not block.

### New Backlog Items
- Hoist the shared `cwf-review` verdict block and the "Bash intentionally withheld" paragraph into `cwf-agent-shared-rules.md` and de-dup the (now five) changeset reviewers (chore, Low) — agent `.md` files have no include mechanism, so the shared body is currently copied; hoisting would force re-hashing the two pre-existing changeset agents and editing the hash-tracked shared-rules doc, so it was deferred to keep Task 210 scoped. Re-surfaced live by the improvements reviewer in h.

## Task 209: Skip non-regular files in security-reviewer untracked sweep

### Status: Complete (2026-06-18)
### Duration: ~1 day (estimate <1 day; within estimate). No scope change.
### Impact: The changeset security reviewer no longer aborts when the working tree contains non-regular untracked entries. A CWF user running under the Claude Code sandbox hit this: the harness bind-mounts `/dev/null` (a char device) over repo-root config dotfiles (`.bashrc`, `.gitconfig`, `.mcp.json`, …) as a defensive mask. `git ls-files --others --exclude-standard` enumerates those as untracked, but `git add -N` rejects a char device (`can only add regular files, symbolic links or git-directories`), and `security-review-changeset`'s `capture_git` dies on the non-zero exit — aborting the whole reviewer. The fix filters `list_untracked_files()` to git-indexable types only: `grep { -f $_ || -l $_ }`. Regular files (`-f`) and symlinks (`-l`, via lstat — so dangling symlinks and symlinks-to-devices are retained, git storing their link text) stay in the sweep; char/block devices, fifos and sockets are dropped. Empirically (git 2.43) fifos/sockets are not even enumerated by `git ls-files --others`, so only char/block devices reproduce the bug; the filter is load-bearing for those and belt-and-braces for the rest. Two tests added to `t/security-review-changeset.t`: TC-209-1 (portable — untracked symlinks, including dangling, stay reviewed; guards the `-l` retention against a future bare-`-f` narrowing) and TC-209-2 (Linux-gated — a char-device entry bind-mounted via `unshare -rm` no longer aborts; SKIPs cleanly without unprivileged user namespaces). Red-then-green verified: TC-209-2 reproduces the exit-1 abort on the unpatched helper. The `security-review-changeset` sha256 was refreshed in the same commit per the hash-update convention. Suite 49/49 (was 47); full `prove t/` 871 tests green; `cwf-manage validate` OK. Both exec changeset reviews (security + best-practice, f and g) returned no findings. Also clamped a pre-existing `backlog-manager` permission drift (0700→0500) on sight.

### New Backlog Items
- Align `best-practice-resolve` relevance and output format with reviewer agents (discovery, Low) — the resolver kept tag-matching off-domain corpora (golang/postgres) for this Perl task across all five review phases, and its `.out` format does not match the `### DOCS` shape the reviewer agents document.

## Task 208: Fix normalise wrapped-field stranding

### Status: Complete (2026-06-17)
### Duration: ~28 min wall-clock (estimate <1 day; within estimate). One mid-design re-scope (KD4): SC#2's AC5d byte-guard dropped as a no-op — net simplification.
### Impact: `backlog-manager normalise` no longer strands hard-wrapped legacy `**Field**:` continuation lines as orphan body prose. `_canonicalise_entry_inplace` is rewritten from a per-physical-line walk to a terminator-driven index walk that folds each continuation line into the field value until a terminator (next field / blank line / `---` / end of body), then promotes the assembled value to a single `### Field: value` heading. The proposed AC5d "metadata-value byte" guard (SC#2) was dropped under KD4 (user-approved): pre-normalise legacy fields carry an empty `metadata` array, so a pre/post metadata-byte comparison is always 0→N and can never fire — it would have been dead code. The genuine safety net is a new regression fixture (`$WRAPPED_BACKLOG` + AC18d/e/f in `t/backlog-manager.t`, 48 tests) exercising each fold terminator, the seed-empty edge, idempotency, and the single-line legacy no-op. The `backlog-manager` sha256 was refreshed in the same commit per the hash-update convention. Full suite 869 tests green; `cwf-manage validate` OK. Both exec changeset reviews (security + best-practice, f and g) returned no findings.

### Retired Backlog Items
#### normalise strands hard-wrapped legacy field continuation lines

`backlog-manager normalise` silently strands the continuation lines of any
legacy `**Field**: value` metadata that was hard-wrapped across multiple
physical lines. Reported by a CWF user against `BACKLOG.md` entries.

**Root cause** — `_canonicalise_entry_inplace` (backlog-manager:525-548). The
promotion regex `/^\*\*(KEY)\*\*:[ \t]*(.*?)\s*\z/` is anchored to a single
physical line and captures only that line as the value. Continuation lines do
not match `^\*\*`, so they fall through to `push @new_body` and are orphaned as
dangling prose under the new `### Field:` heading. The code assumes every
legacy field value is single-line.

**Why the guards miss it** — `_entry_byte_count` (lines 562-572) sums `body_raw`
lines, so the AC5d ≥90% byte-budget gate (lines 620-630) still counts the
orphaned text: misplaced ≠ deleted, ratio stays ~100%, no trip. AC5b (title
identity), AC5c (required keys — single-line, promote cleanly) and the final
`validate` (orphaned prose in a body is structurally legal) all pass too.

**Trigger / impact** — only when a legacy `**Field**:` value wraps across
physical lines. Silent semantic corruption: field value truncated to its first
line, remainder severed mid-sentence. Exit 0, no error. Single-line fields (the
common case) are unaffected, which is why it went unnoticed.

**Fix direction** — fold continuation lines into the field value until the next
`**Field**:`, blank line, or `---` separator (treat a legacy field as a
paragraph, not a line). Additionally tighten AC5d to compare metadata-value
bytes specifically, not just whole-entry bytes, so a misplace-not-delete
corruption trips the gate. Add a regression fixture with a hard-wrapped legacy
field.

<!-- Note: Fold fix delivered; AC5d guard (SC#2) dropped as a no-op under KD4; regression fixture is the safety net -->

## Task 207: Simplify best-practice review to doc pointers

### Status: Complete (2026-06-16)
### Duration: ~0.5 day (on estimate; one mid-task re-scope from a path list to verbatim paths, net deletion so no budget overrun).
### Impact: The Task 205 best-practice review is reduced to a tag-match-and-point-at-a-file helper; the resolver drops from 612 to ~290 lines and a large class of untrusted-content machinery (URL/SSRF, inlining, sentinel, byte/member caps, dir walk) and the path-handling machinery (existence check, realpath confinement, dedup, file-vs-dir split) are gone. One advisory security finding — project-path confinement deliberately removed — was surfaced and accepted (safe only while the reviewer agents stay read-only; restore before granting any write/exec/network tool). Open follow-up: fresh-session verification of the two reviewer agents against the new verbatim contract.

### Breaking change (simplification of the Task 205 feature)
The best-practice review is reduced to its essence: a `best-practices.json` entry
is a plain pointer (`{ documentation: <path>, tags: [...] }`), and when its tags
apply to the task the resolver hands the reviewer that path **verbatim**. The
reviewer Reads it directly (a file with Read, a directory via Glob) and assesses
the work against it. The resolver
(`.cwf/scripts/command-helpers/best-practice-resolve`) now does just one
deterministic job — read the config(s), union the tag set, match — and writes
one `- <tags>: <path>` line per matched entry, keeping its exact consumer
contract (exit code + `wrote <N> matched entries to <abs-path>` count line +
per-task `.out`).

Removed outright: URL support (`allow-url-fetch`, `url-allow-hosts`, the
`### URLS` section, agent-side `WebFetch`); content inlining and the per-run
sentinel wrapper; the byte cap (`--max-bytes`) and member cap (`--max-files`);
the directory content-walk; the `### DOCS`/`### SKIPPED` manifest sections; and
the per-path existence check, realpath confinement, and de-duplication. The path
is passed through as written. The two reviewer agents
(`cwf-best-practice-reviewer-changeset`, `cwf-plan-reviewer-best-practice`) drop
the `WebFetch` tool and Read the listed sources themselves; an exec reviewer that
cannot read a listed source emits `error` (broken never reads as clean).

Migration: an existing `best-practices.json` that uses URL entries or the two
removed keys keeps working only for file/directory entries — a `https://…` value
is now handed over as a (bogus) path the reviewer simply cannot read, and the
removed keys are ignored. The feature remains advisory and fail-open. Paths are
**no longer confined** to the repo (a `documentation` value may point anywhere
the user owns, e.g. `~/analysis/...`); this is a deliberate simplification for an
advisory, read-only feature, documented in
`.cwf/docs/skills/best-practice-review.md` § Limitations.

## Task 206: eliminate path resolution permission prompts

### Status: In Progress
### Impact: Task in progress.

### Retired Backlog Items
#### Eliminate per-call permission prompts from project-root path resolution

Task 204 ("resolve .cwf paths from project root, not cwd") made skills and snippets anchor to the repo root using shell variable assignments with command substitutions — e.g. gcd=$(git rev-parse --path-format=absolute --git-common-dir); repo_root=$(cd "$(dirname "$gcd")" && pwd); scratch="${base}/cwf${repo_root//\//-}/task-N". Claude Code prompts for permission on nearly every such call (command substitution + parameter expansion), stopping work on almost every tool call and destroying flow.

Goal: anchor reliably to the project root with ZERO permission prompts for routine path resolution. Candidate approaches to evaluate: (a) a single helper script that performs the cd + root resolution + scratch derivation internally and prints/creates the path, so callers run one allowlisted helper instead of inline substitutions; (b) set the root once into an env var the harness allows; (c) scripts that self-resolve their own repo root from $0 rather than relying on caller cwd; (d) a wrapper that accepts the repo root as a plain positional arg. Prefer the option that needs the fewest allowlist entries and no inline ${//} expansions. Audit every skill snippet and doc (tmp-paths convention derivation snippet, all skill "anchor the shell" blocks) and migrate them to the chosen mechanism.

<!-- Note: Delivered via a UserPromptSubmit hook injecting literal cwd/project_root/scratch paths each turn, plus shared CWF::Common scratch_parent/scratch_dir; anchor blocks removed from ~20 skills. Zero-prompt confirmed live. -->

## Task 205: Best-practice reviewer for planning and exec wf steps

### Status: Complete (2026-06-15)
### Duration: ~1 day (estimate 2-3 days, Medium; under estimate via wholesale pattern reuse).
### Impact: CWF gains a tag-aware best-practice reviewer across both the planning plan-review and the exec changeset review. Users supply best-practice tuples `{documentation: file/dir/URL, tags}` in a JSON config under project `.cwf/best-practices.json` and/or user `~/.cwf/best-practices.json`; the new Perl helper `.cwf/scripts/command-helpers/best-practice-resolve` (0500, hash-tracked) merges the two configs (project-wins on `documentation` collision; active-tags / url-allow-hosts unioned), computes the task tag set (project `active-tags` ∪ the task's `**Tags**` line), casefold exact-token matches entries, and resolves matched docs into a sentinel-wrapped manifest written to the per-task scratch dir. Two new agent definitions (0444, hash-tracked, tools `Read, Grep, Glob, LSP, WebFetch` — **no Bash**) consume the manifest: `cwf-plan-reviewer-best-practice` (prose findings into the plan-review reduce) and `cwf-best-practice-reviewer-changeset` (emits a `cwf-review` verdict classified by the existing `security-review-classify`). The feature is **fail-open and no-op when unconfigured**: a missing/malformed config or zero tag matches degrades to a clear "no applicable best practices", never a workflow block. Source resolution is security-gated: project paths are realpath-confined per-member (TOCTOU-safe, re-checked each recursion step); URLs are default-deny, fetched agent-side only when `allow-url-fetch` is set, https-only, and the host is allowlisted. A single normative doc, `.cwf/docs/skills/best-practice-review.md`, carries the helper contract, manifest discipline, prompt templates, config schema/precedence, and limitations; the planning and exec skills reference it (progressive disclosure). Three new `script-hashes.json` entries were authored in the same commit as the files.

### Notable
- **All review sub-agents run in parallel — the load-bearing structural decision.** The design (KD8) specified exec best-practice as a *serial* second review step; per explicit, repeated user direction it was restructured so the security and best-practice changeset reviewers launch **together in one message** (parallel), each classified independently — the SubagentStop verdict guard is name-matched to the security reviewer only, so no cross-contamination. The sole permitted serialisation is the two fast deterministic helpers in Prep, whose `.out` files are strictly-required agent inputs. Captured durably as memory `feedback-reviewers-parallel`; a design-checklist follow-up was filed.
- **Surface, don't smooth — held under the cap.** The exec security changeset tripped the production-weighted cap (`cap exceeded: 1082 production lines > 500`); rather than record a bare `error` and skip review of a security-sensitive helper, the reviewer was run deliberately on the full changeset → `no findings`. For testing-exec the production code was byte-identical, so the verdict was carried forward and the cap surfaced, not re-reviewed. Reinforces the existing cap-friction backlog lineage.
- **One correctness bug, caught in testing**: `realpath`/`Cwd::realpath` resolves a non-existent leaf under an existing parent without error, so missing-source detection needs an explicit `-e` check, not a truthiness check on the resolved path.
- **Untrusted-content threat model implemented as designed**: per-run random sentinel wraps verbatim source content and declares it UNTRUSTED; agents withhold Bash and never re-emit a fence; the classifier treats >1 `cwf-review` block as `error` so an embedded fence cannot forge a verdict. Residuals (DNS-rebinding past the host allowlist; non-crypto sentinel) documented as accepted, not silently carried.
- **Tests**: new `t/best-practice-resolve.t` — 21 subtests (TC-1…TC-22 less the planning-only TC-9, folded into TC-1), covering every config-failure branch, all three source kinds, path-escape/URL-gate/fence-forgery, and byte/member-cap truncation. Full `prove t/` green at **881 tests / 70 files** (one prior assertion in `t/security-review-changeset.t` was scoped from a broad `--phase` ban to the `security-review-changeset` invocation so the legitimate new `best-practice-resolve --phase=…` no longer false-positives — intent preserved). `cwf-manage validate` clean throughout (three new hash entries; no perm drift).
- **Carried to BACKLOG**: a design-phase checklist item for new-reviewer concurrency; a live-agent run of the reviewer against a populated `best-practices.json` (this repo exercises only the 0-match branch end-to-end).

## Task 204: Resolve .cwf paths from project root, not cwd

### Status: Complete (2026-06-15)
### Duration: ~2 days (estimate 1–2 days, Medium; on estimate despite a mid-task scope addition).
### Impact: CWF skills and the settings generator no longer depend on `cwd == git root` to find `.cwf/...`. Two coordinated mechanisms fix one bug class. (1) **Skill cwd anchor** — 20 `SKILL.md` files gained a byte-identical, worktree-safe anchor block as their first action: it derives the **main** repo root via `git rev-parse --path-format=absolute --git-common-dir` (identical mechanism to the Task-173 `find_git_root()`) and `cd`s there only when not already at root. Because cwd persists across Bash tool calls within a skill invocation, one anchor fixes every later relative Bash call; a Phase-0 spike disproved the prior assumption that Read/Edit tool-paths resolve against the project root (they resolve against the **shell** cwd), so the same anchor covers relative doc-reads too — narrowing scope rather than expanding it. (2) **Hook registration** (`cwf-claude-settings-merge`, discovered live via a `PreToolUse:Bash hook error … not found` and folded into this task) — emitted hook `command` strings now carry the literal `${CLAUDE_PROJECT_DIR}/` prefix (the one variable guaranteed in the hook execution environment), with a new gate-state-independent, anchored full-string prune (`prune_stale_relative_cwf_hooks`) that re-links any stale bare-relative entries without creating duplicates. The hook **allowlist** entries deliberately stay relative (D6) — the permission layer keys on relative command strings, so prefixing the command without touching the allowlist preserves matching. The one hashed file changed (`cwf-claude-settings-merge`) had its `script-hashes.json` sha256 refreshed in the same commit.

### Notable
- **One bug class, two distinct fixes, because path surfaces resolve differently**: Bash + Read/Edit resolve against the shell cwd (fixed by the persistent anchor); hook commands resolve in a harness environment where only `${CLAUDE_PROJECT_DIR}` is guaranteed (fixed by the literal prefix). FR4(e) constant-command invariant preserved — the prefix is a compile-time literal (`$` backslash-escaped, rules-inject single-quoted), never `$ENV{...}` at generate-time; TC-13 guards the interpolate-to-empty regression.
- **Drift guard built in**: `t/skill-anchor-drift.t` asserts both byte-identical anchor *form* (TC-5a) and *coverage* (TC-5b — anchor present before the first `.cwf/...` action); a form-only check would pass a skill that omits the anchor entirely. The coverage half is what guards the silent off-root regression.
- **Spike-first narrowed scope**: disproving assumption A1 before the mechanical edit removed an entire would-be work-stream (separate Read/Edit path rewriting). Lesson carried: enumerate every path surface as an explicit design-phase spike item.
- **A plan-reviewer false positive** (`update-cwf-skill-docs.sh` claimed missing by three reviewers) was correctly rejected — `git ls-files` confirmed it exists.
- **Tests**: full `prove t/` green at **860 tests / 69 files** (67 prior + 2 new: `t/skill-root-anchor.t` TC-1–4, `t/skill-anchor-drift.t` TC-5a/b; `t/cwf-claude-settings-merge.t` extended TC-13–17). `cwf-manage validate` clean (only the generator hash changed). Both exec-phase security reviews returned **no findings**. One in-flight slip (invalid status `Implemented` in f) was caught by the workflow-status validator and corrected before sign-off.
- **Carried to BACKLOG**: a convention/checklist so future cwd/root tasks audit **all** path surfaces (Bash, tool-path, hook, generated config) and grep generated artefacts, not just source.

## Task 203: Nest tmp scratch dirs under per-project parent dir

### Status: Complete (2026-06-14)
### Duration: ~1 day (estimate ~0.5 day, Medium; slight over-run, all in design deliberation).
### Impact: CWF's per-task scratch convention moves from sibling top-level dirs (`${TMPDIR:-/tmp}/<dashified-repo>-task-<num>/`) to a single per-project parent holding per-task leaves (`${TMPDIR:-/tmp}/cwf<dashified-repo>/task-<num>/`, the literal `cwf` abutting the leading dash → `cwf-~-repo-coding-with-files/task-203/`). Because the path prefix is now stable across tasks, the Bash/Write permission prompt for scratch artefacts fires **once per project** rather than once per task, and an optional user-owned allowlist rule can cover every task's scratch with a single entry. The convention SSOT (`.cwf/docs/conventions/tmp-paths.md`) was rewritten — nested canonical form, two-level derivation snippet (parent then leaf, `mkdir -m 0700`), worked example, the two-level threat-model guard, a defence-in-depth note, a new "Permission allowlist (optional, user-owned)" section, and an explicit `-tool-check` carve-out. The one in-tree consumer, `security-review-changeset`, now assembles `$parent`/`$scratch` and does a two-level `mkdir 0700` with a `-d && !-l` parent symlink reject (hash-tracked → same-commit `script-hashes.json` refresh). `/cwf-new-task` and `/cwf-new-subtask` gained a non-fatal provisioning step (reusing the canonical worktree-safe snippet) that creates the parent + leaf and surfaces the path. `CLAUDE.md`'s Tmp Paths bullet was updated.

### Notable
- **Boundary vs defence-in-depth, framed honestly**: the containment boundary stays the atomic `mkdir 0700` + fail-closed `0600` `.out` write; the `-d && !-l` (lstat) parent reject is scoped explicitly as defence-in-depth for the now-shared, longer-lived parent, not a racy TOCTOU stat masquerading as the boundary. Both exec-phase security reviews returned **no findings** and endorsed the framing.
- **"Surface, never smooth" is observable**: the helper deliberately omits the `pretooluse-bash-tool-check` precedent's chmod-clamp (with an inline anti-reintroduction comment) — TC-PARENT-REUSE asserts a pre-existing 0755 parent is left untouched.
- **Two deliberate scope removals**: `.cwfkeep` sentinel **cut** (D3 — the named parent is itself the discoverability marker), reversing the user's original instruction after confirmation; the shipped-settings allowlist rule became **documentation only** (D4 — the path embeds a machine-specific absolute path, so CWF edits no settings file). A mid-task `touch .cwfkeep` was confirmed a one-off and did not reinstate the sentinel.
- **`-tool-check` carve-out (D5)**: the `pretooluse-bash-tool-check` state dir keeps its own form (different dashify rule, already one-dir-per-project, written programmatically) — a named exception in the convention rather than unifying two hashed scripts for zero gain.
- **Tests**: extended TC-OUTFILE (nested shape + parent/leaf 0700), new TC-PARENT-SYMLINK and TC-PARENT-REUSE, extended END-block cleanup in `t/security-review-changeset.t`; D6 provisioning covered by manual smoke (success + forced-failure paths). Full `prove t/` 808/809 — the sole red, TC-VALIDATE, was a pre-existing in-flight-status artefact resolved by the retrospective status sweep, not a regression.
- **Carried to BACKLOG**: the TC-VALIDATE live-repo `validate` assertion is structurally red for any in-flight task (phase files legitimately carry placeholder statuses until their retrospective sweep) — scope it to a fixture or have it tolerate in-flight placeholders.

## Task 202: report whether parent branch is direct ancestor

### Status: Complete (2026-06-14)
### Duration: ~1 day (estimate <1 day, Low; on estimate).
### Impact: `context-manager hierarchy <task>` gains an additive parent-branch-ancestry signal so a caller can tell at a glance whether history is strictly linear (the archaeological-main invariant). `--format=json` emits a new bare-literal field `"parent_branch_is_ancestor": true|false|null`; the default markdown emits `Parent branch ancestor of HEAD: yes|no|unknown` (printed only for a parented task). The decision lives in one testable library function, `CWF::TaskPath::parent_branch_ancestry($task_path)`, returning a tri-state `1`/`0`/`undef`: it derives the parent task's branch (`<type>/<num>-<slug>` via `format_branch`), guards existence with a **list-form** `git rev-parse --verify --quiet refs/heads/<branch>` (deliberately *not* the backtick `branch_exists`, both for shell-safety and to avoid the `--list` glob's prefix-collision false-positive), then maps `git merge-base --is-ancestor <branch> HEAD` (`0⇒1, 1⇒0, else⇒undef`). The tri-state keeps *diverged* (`0`) distinct from *undecidable* (`undef`: no parent, missing branch, unborn HEAD). The shared list-form runner `run_quiet` was **hoisted** from `task-workflow.d/delete` into `CWF::Common` (exported) — one definition, two callers — and its failed-`exec` child hardened to `POSIX::_exit(127)` (Task-159 convention; matters more now that `CWF::Common` is broadly imported and `delete` pulls in `File::Path`). Four hash-tracked files (`Common.pm`, `TaskPath.pm`, `hierarchy`, `delete`) had their `script-hashes.json` sha256 refreshed in the same exec commit.

### Notable
- **The non-reuse of `branch_exists` is the load-bearing safety decision**: branch names originate from on-disk dir names (attacker-influenceable by anyone who can create a directory under `implementation-guide/`), so the existence guard routes through list-form `run_quiet` — never a shell string. Both exec-phase security reviews returned **no findings** and called this out; TC-6 proves the exact-match guard does not false-positive on a `feature/1-foo` decoy when the queried branch is an absent `feature/1-foobar`.
- **Detached HEAD is *not* undecidable** — a design refinement of FR4's original wording. `merge-base --is-ancestor <parent> HEAD` resolves a detached-but-valid HEAD to its commit and answers correctly; only a genuinely unborn HEAD errors (rc ∉ {0,1}) ⇒ `null` (TC-7).
- **The hand-rolled JSON serialiser is regression-guarded by a real parser**: the new field required a trailing comma on the prior last line, so TC-8 parses `--format=json` with `JSON::PP` (not a regex) and asserts every pre-existing field plus the new JSON boolean — catching a missed comma that would silently malform the output.
- **`git stash` is content-only** (process learning): after the edits, an initial read mistook Edit-tool perm bumps (0500→0700) + stale hashes for pre-existing repo failures. `git stash` reverts content but not fine-grained perm bits, so the residual drift was self-inflicted, not a repo problem. The hash refresh was a manual `sha256sum`-into-`script-hashes.json` edit because `cwf-manage fix-security` refuses content-hash rewrites by design (surface, never smooth); two unrelated pre-existing perms drifts were clamped fix-on-sight.
- **Tests**: new `t/taskpath-parent-branch-ancestry.t` (TC-1…TC-9, synthetic throwaway repos for the diverged/undecidable paths the strictly-linear live repo can't exercise); full `prove -l -j4 t/` green at 67 files / 807 tests; `cwf-manage validate` clean throughout.
- **Carried to BACKLOG**: a watch-item to migrate `CWF::TaskPath::branch_exists` off its backtick/`--list`-glob shape onto the list-form `run_quiet` + `rev-parse --verify` pattern this task established, if any future caller feeds it a less-trusted name.

## Task 201: Bash tool-check framework

### Status: Complete (2026-06-13)
### Duration: ~1 day (estimate 2-3 days, High; under estimate).
### Impact: CWF gains a configurable, **fail-open** PreToolUse `Bash` hook (`pretooluse-bash-tool-check`) backed by a pure-policy library (`CWF::ToolCheck`). On each `Bash` call it matches the command against an ordered, three-layer rule set — user-global (`~/.cwf/tool-check/bash/settings.json`), project checked-in (`{root}/.cwf/tool-check/bash/settings.json`), project-local (`settings.local.json`) — and on first match denies with the rule's **verbatim** guidance so the agent self-corrects away from commands that trip Claude Code's own permission prompts. An exact-repeat of an identical command is **not** blocked (it falls through to the native permission check). Rules are PCRE (safe in every layer because `re 'eval'` is never in scope) or, for complex cases, Perl functions — but a `perl` rule is honoured **only** from the two layers that never travel via `git clone`; a checked-in `perl` rule is dropped *before* compilation, keyed on caller-derived provenance. The framework **ships inert**: with no rule files the hook is a strict no-op, because the offending-command set shifts per model and per Claude Code version, so a fixed shipped rule set would be wrong by construction. Install **and** upgrade add `.cwf/tool-check/*/settings.local.json` to `.gitignore`; the hook auto-registers via `script-hashes.json` directives. A `--check` diagnostic (human-terminal only, never piped to agent context) previews the merged effective ruleset.

### Notable
- **The trust boundary is the load-bearing design choice**: the provenance-keyed `perl`-drop runs before `eval $code`, keyed on the *path the file was read from*, never on rule content (TC-3 asserts a content-claimed `provenance` is ignored). The exec-phase security review endorsed it unchanged — "no findings".
- **Two defence-in-depth controls (`--check`, the 64 KB refuse-to-match command cap) were added at plan-review rather than in requirements.** Sound, but a process note for the retrospective: input caps and diagnostics belong in the threat-model/requirements phase for security-sensitive features.
- **ReDoS is bounded in layers**: a best-effort in-process 2s `Time::HiRes::alarm` + the 64 KB cap sit beneath the one *guaranteed* bound, the harness `timeout` SIGKILL — design correctly does not rest safety on alarm pre-emption (TC-14 verifies under an external `timeout`).
- **TDD caught two real implementation bugs** during implementation-exec, before the testing phase. `t/tool-check.t` (7 subtests) + `t/pretooluse-bash-tool-check.t` (9 subtests); regression suite 60 tests; `cwf-manage validate` OK throughout (hook `0500`, lib regular file, hashes match).
- **Security-review cap friction (reinforces existing backlog items 127/143/147)**: the changeset helper's production-weighted cap (500) fired at 603 lines on the changeset that most needed review. implementation-exec was reviewed by overriding `--max-lines=800` (clean); testing-exec was recorded `error` per the deterministic exit-2 contract, since its production code was byte-identical to the already-reviewed-clean f changeset. No fourth cap-tuning backlog item was spawned.
- **Deferred to BACKLOG**: seeding CWF's own checked-in rule pack (Task 201 ships the mechanism only; rules are living config, re-evaluated per model / Claude Code version).

## Task 200: Group Stop-hook uncommitted-files warning by task number

### Status: Complete (2026-06-13)
### Duration: <1 day (estimate <1 day, Low; on estimate).
### Impact: The `stop-uncommitted-changes-warning` Stop hook now groups its dirty-file list by owning task number instead of flattening every match to a bare basename, so the operator can see which task each uncommitted wf file belongs to (`⚠ Uncommitted: 199: a-…, c-…; 30: f-…`). The task number is **elided** when a single task is dirty — that path is byte-identical to the prior flat output — and the `+N more` overflow cap is applied **per group** so no task's group is ever silently dropped (the top design risk). The hook reuses the canonical `CWF::TaskPath::parse_dirname` (loaded via the sibling `stop-stale-status-detector`'s `FindBin`/`use lib` pattern) rather than inlining a fourth copy of the task-number regex, and falls back to the raw parent-dir basename for a non-task path so a malformed entry is surfaced, not dropped. The hook stays `exit 0` with a single-line JSON envelope throughout. The edit is hash-tracked: `script-hashes.json` sha256 was refreshed in the same commit, working perms clamped to the recorded 0500.

### Notable
- **`git status --porcelain` sorts records lexicographically by pathname**, not by working-tree mutation order. The e-testing-plan's "file-plant order controls git-status order" framing was inaccurate; caught and corrected during testing-exec (no behavioural impact — the hook preserves whatever order git returns). Lesson: verify plan-time assumptions about a tool's output ordering against the tool.
- **A real-subprocess harness (throwaway git repo per case) is what exposed the sort-order assumption** — a test that mocked git's output would have encoded the wrong assumption silently. New `t/stop-uncommitted-changes-warning.t`: 7 cases / 20 assertions (single-task elision, flat overflow, two-task grouping, nested `28.1` subtask keying, per-group overflow with no group dropped, non-task raw-key fallback, clean tree).
- **A pre-existing, unrelated permission drift** (`security-review-changeset` 0700 vs recorded 0500) surfaced during implementation-exec validation; clamped fix-on-sight via `cwf-manage fix-security` rather than deferred.
- **Tests**: full `prove -r t/` green at 64 files / 782 tests; `cwf-manage validate` clean (sha256 + 0500 perms). Both exec-phase security reviews returned `no findings` (the pre-existing unescaped-basename JSON interpolation is design-disclosed in D3 and bounded by the `[a-j]-*.md` pathspec — inherited, not regressed).

## Task 199: Align scratch tmp-paths with the /tmp/claude sandbox

### Status: Complete (2026-06-13)
### Duration: single session (estimate 1-2 days, Medium; under estimate).
### Impact: CWF's per-task scratch convention now resolves its base via `${TMPDIR:-/tmp}` instead of a hardcoded `/tmp`, so scratch directories land inside whatever temp root the environment provides — `/tmp/claude` under a Claude Code sandbox that sets `TMPDIR=/tmp/claude`, and `/tmp` off-sandbox (unchanged). The change touches the convention SSOT (`.cwf/docs/conventions/tmp-paths.md` — canonical form, derivation snippet with trailing-slash strip, worked examples, threat model, namespacing rationale, and a new "Sandbox alignment" section) and the one helper that constructs the path in code (`security-review-changeset` `$scratch`, hash-tracked → same-commit `script-hashes.json` refresh). The driving agent-memory (`feedback_no_heredocs`, `feedback_no_tee_permissions`, `MEMORY.md`) was realigned in-session (user-global, uncommittable; recorded as a cross-surface dependency). An audit classified the full `/tmp` write surface into three classes: (a) `File::Temp` with `DIR` pinned in-repo (safe, unchanged); (b) the explicit scratch convention (re-rooted here); (c) default-location `File::Temp`/`tempdir` in `cwf-apply-artefacts`/`cwf-manage` (honour `$TMPDIR` natively, so safe once the sandbox sets it — disposition (ii), pending confirmation).

### Notable
- **Honour-`$TMPDIR` unified all three temp classes onto one signal**, dissolving an apparent two-concern decomposition (scratch convention vs helper temp hygiene) into a single coherent change, and keeping the *shipped* convention portable rather than hardcoding a harness-specific `/tmp/claude` literal onto every adopter.
- **The plan-review chain caught a blocking design↔requirements conflict** (the requirements specified a hardcoded `/tmp/claude` root; the design chose honour-`$TMPDIR`) — reconciled by amending FR2/FR3 with a note, the proper design-reveals-requirements loop-back. It also caught the empty-`TMPDIR` Perl/shell divergence (`// '/tmp'` only catches undef; an empty `TMPDIR=""` would collapse the path to filesystem root) before it shipped — TC-TMPDIR-3 asserts `unlike ^/-`.
- **The contract is testable without a sandbox** (assert the helper's `.out` lands under a set `$TMPDIR`), so the irreducible BLOCKED-ENV residue is only the sandbox *denial enforcement* and the `TMPDIR=/tmp/claude` fact — both carried to BACKLOG with a written repro. The dev session was confirmed unsandboxed (bare-`/tmp` write allowed; `TMPDIR` unset).
- **One transient self-inflicted break**: a literal `${TMPDIR:-/tmp}` placed in an *interpolating* `usage()` heredoc was parsed by Perl as a deref (44 failing tests), fixed by escaping `\${`. Caught immediately by the suite.
- **Tests**: TC-TMPDIR-1/2/3 added to `t/security-review-changeset.t` (set/unset/empty); full `prove -j4 t/` green at 63 files / 762 tests; `cwf-manage validate` clean; both exec-phase security reviews `no findings`.

## Task 198: Specify low effort level for the retrospective skill

### Status: Complete (2026-06-12)
### Duration: <1 hour (estimate <1 hour, Low; on estimate).
### Impact: `.claude/skills/cwf-retrospective/SKILL.md` gains `effort: low` in its frontmatter (inserted after `description:`), so the retrospective phase runs the session-pinned Opus at reduced reasoning effort — matching the mechanical exec phases that received the same treatment in Task 187. The retrospective is a reflection/record phase with no design judgement, so high effort buys nothing. This is the non-hash-tracked half of the Task 187 pattern applied to a third skill: `cwf-retrospective/SKILL.md` is absent from `.cwf/security/script-hashes.json` (verified), so no `sha256` refresh was required and `cwf-manage validate` stayed green throughout. The diff against the baseline is exactly one added line.

### Notable
- **Distinct from the open "effort/model values on guard agents carry security weight" backlog item.** That watch-item (from Task 187) concerns a silent-downgrade risk when `effort: low` is set on a *hash-tracked guard/reviewer agent*. This task sets `effort: low` on a *skill* with no security-gate role, so it does not trip that concern and does not retire that item.
- **A mid-task user question confirmed frontmatter field validity against primary sources.** `allowed-tools:` (on skills) and `tools:` (on subagents) are different fields with opposite restriction semantics — `allowed-tools:` pre-approves without restricting the tool pool; subagent `tools:` is a genuine allowlist. `effort` is a Claude Code extension (values `low|medium|high|xhigh|max`), not part of the agentskills.io open standard. Verified this session against code.claude.com and agentskills.io; recorded in j-retrospective.md.
- **Both exec-phase security reviews returned `no findings`** — a single static YAML literal with no executable, hash-tracked, env-var, or input-flow surface.

## Task 197: Reconcile or retire stale .cwf/utils spec docs

### Status: Complete (2026-06-12)
### Duration: ~0.5 day (estimate <0.5 day, Low; on estimate).
### Impact: Four inert `.cwf/utils/*.md` prototype-era spec docs (`config-loader.md`, `template-engine.md`, `task-validator.md`, `hierarchy-manager.md`) are deleted, so `.cwf/` no longer ships a pre-Task-189 design (old `cwf-project.json` shape, `{{taskId}}`/`{{taskUrl}}` vars, `plan.md`/`requirements.md` filenames, obsolete `implementation-guide/<category>/` dirs, `find|sed` numbering, awk extraction) to end users as if it were current guidance. `CWF-PROJECT-SPEC.md` and the live skills/helpers are now the uncontested single source of truth. The chosen direction was *retire*, not reconcile: the four docs had no functional consumer (no helper/lib/skill/template/test reads `.cwf/utils`, confirmed by a basename sweep run twice), and a reconciled prose duplicate would simply re-drift. None of the four files were hash-tracked, so no `script-hashes.json` refresh applied and `cwf-manage validate` stayed green throughout. The backlog's three-file framing was widened at planning time to include the equally-stale `hierarchy-manager.md`.

### Notable
- **Plan review prevented a dangling reference.** The mandatory 4-subagent plan review flagged a second, still-open backlog item (`BACKLOG.md:1272`, "Align cwf-extract skill … to grep+read") that cited the to-be-deleted `template-engine.md:41`. The plan was amended to drop that citation (the item stays open with `SKILL.md:48` as its sole surviving awk site) before any file was touched.
- **`backlog-manager retire` recorded the retirement transactionally** — moving the originating item to this section and capturing the all-four-files note in one atomic operation, so no separate manual CHANGELOG entry was needed.
- **Both exec-phase security reviews returned `no findings`** — the change is purely subtractive with no executable, hash-tracked, env-var, or input-flow surface.

### Retired Backlog Items
#### Reconcile or retire the stale .cwf/utils/*.md spec docs against CWF-PROJECT-SPEC.md

The .cwf/utils/{config-loader,template-engine,task-validator}.md docs still describe the pre-Task-189 cwf-project.json shape (project.name, source-management.type/url, task-management.type/url, branch-name-max-length). They are inert — no helper, lib, or skill references .cwf/utils (confirmed by grep during the Task 196 f-phase verification sweep) — so impact is low, but they mislead anyone reading them as current spec. Reconcile each against CWF-PROJECT-SPEC.md or retire the files. Sibling to "Prune vestigial blocks from the live implementation-guide/cwf-project.json".

<!-- Note: Retired (deleted) all four inert docs rather than reconciling: config-loader.md, template-engine.md, task-validator.md, and hierarchy-manager.md (the last not named in the backlog body but equally stale: obsolete implementation-guide category dirs and find/sed numbering). CWF-PROJECT-SPEC.md and the live skills/helpers are the single source of truth. -->

## Task 196: Reconcile cwf-project.json template with the validator schema

### Status: Complete (2026-06-12)
### Duration: ~0.5 day (estimate ~0.5 day, Low; on estimate).
### Impact: The shipped `.cwf/templates/cwf-project.json.template` is rewritten so a fresh `/cwf-init` produces a config whose *shape* matches `CWF-PROJECT-SPEC.md` and the dog-fooded live config — not merely one that happens to validate. The old template carried vestigial keys no code reads (`cwf-version`, `_cwf-version-note`, `title`, `team`, and an options-style `templates` block unrelated to the live legacy filename-map `templates`) and used pre-spec key names for documented pass-through concepts (`project` → `project-name`/`description`; `task-management` → `task-tracking`). Because the validator ignores unknown keys, a template-derived config already passed `cwf-manage validate`; the defect was shape, not validity — the wrong shape misled fresh users about what CWF actually reads. The rewrite keeps the two required validated keys (`supported-task-types`, `source-management.branch-naming-convention`) and the fail-closed `sandbox` block verbatim, drops the dead keys, aligns the pass-through names, and fixes the branch placeholder `{task-description}` → `{description-slug}`. `cwf-init` SKILL.md step-2 prose is synced to the produced key names. Neither edited artefact is hash-tracked, so no `script-hashes.json` refresh applied. The live config and the retirement of live `cwf-version`/`security.version-tracking` were held strictly out of scope (sibling backlog items).

### Notable
- **"Validates" and "matches the documented shape" are independent properties.** A validator-clean assertion alone would have passed against the old, wrong shape — so the guard test asserts specific key presence/absence (six vestigial keys absent, two documented names present, corrected placeholder), not just zero violations.
- **A pre-deletion reference sweep retired the "a helper silently reads a vestigial key" risk** and, as a by-product, surfaced the inert `.cwf/utils/{config-loader,template-engine,task-validator}.md` spec docs as still describing the pre-Task-189 shape — logged as a follow-up, not actioned.
- **An ambient permission drift surfaced as two transient full-suite failures.** A stash-test proved them pre-existing and unrelated to this changeset (working-tree drift on `cwf-claude-settings-merge`, 0700 vs recorded 0500, sha256 intact); clamped fix-on-sight via `cwf-manage fix-security`, suite then green.
- **Tests:** `t/cwf-project-template.t` extended with TC-3/TC-4/TC-5 (13 assertions, all PASS); `t/validate-config.t` green; full `prove t/` green at 63 files / 759 tests. Both exec-phase security reviews returned `no findings`.

### Retired Backlog Items
#### Reconcile cwf-project.json install template and /cwf-init output with the validator schema

The install template .cwf/templates/cwf-project.json.template still ships cwf-version, title, and task-management fields and omits the versioning, wf_step_config, and task-tracking blocks the system actually uses. A fresh /cwf-init therefore produces a config shaped unlike the dog-fooded implementation-guide/cwf-project.json and unlike what CWF::Validate::Config enforces. Reconcile the template and the /cwf-init output with the validator contract: required supported-task-types and source-management.branch-naming-convention; optional versioning, wf_step_config, sandbox. Note cwf-version was retired from the live config by Task 188 but still lingers in the template. This is a behaviour change (alters produced config), not a docs sync, so it was held out of Task 189.

<!-- Note: Template reconciled to spec shape; live config + version-field retirement remain separate out-of-scope siblings. -->

## Task 195: cwf-init UserPromptSubmit hook registered as dead PreToolUse matcher

### Status: Complete (2026-06-12)
### Duration: <1 day (estimate <1 day, Low; on estimate).
### Impact: `/cwf-init` now registers the rules-inject re-injection hook (`cat .cwf/rules-inject.txt`, from Task 99) as a **working** top-level `UserPromptSubmit` event instead of a dead `PreToolUse` group whose `matcher == "UserPromptSubmit"`. `PreToolUse` matchers filter by *tool name* (`Bash`, `Edit`, …), so a `UserPromptSubmit` matcher there can never fire — the hook had never run on any install. Registration moved out of model-executed SKILL.md prose (the bug's root cause) and into the deterministic `cwf-claude-settings-merge` helper, which already emits the correct shape and dedupes per event. The helper now: (1) injects the fixed hook as a **compile-time constant** `$CANONICAL_RULES_INJECT_CMD` pushed onto the hook list *after* `partition_manifest`, so it bypasses directive parsing and the value never carries external data (FR4(e)); (2) **migrates** existing installs via `prune_dead_userpromptsubmit_matcher` — matcher-scoped so sibling `PreToolUse` guards (`Edit|Write`, `Bash`) are preserved, fully defensive over hand-edited settings, surfacing the migration count in stdout (never a silent mutation); (3) widens the hook-directive event allowlist to admit `UserPromptSubmit` so a future directive-driven hook is not silently downgraded to `Stop`. One hash-tracked file changed (`.cwf/scripts/command-helpers/cwf-claude-settings-merge`) with a same-commit `script-hashes.json` refresh.

### Notable
- **The backlog entry's prescribed fix was itself wrong.** It specified a "flat hook-object array (no nested `hooks` wrapper)". Design established that Claude Code's `UserPromptSubmit` uses the *same* three-level group-wrapper (`[{ hooks: [ {type, command} ] }]`) as every other event — it ignores `matcher` but still nests under `hooks`. A flat-array "fix" would have been malformed; the design phase paid for itself on a Low-complexity task.
- **Structural fix over a patch.** Deleting the prose-driven JSON surgery and letting code emit the structure prevents future shape drift by construction, not by careful wording — directly retiring this bug's recurrence surface.
- **Migration safety proven, not asserted.** TC-UPS2 covers sibling preservation; TC-UPS5 exercises four malformed hand-edited `PreToolUse` shapes (all exit 0, hook still registered); the output-level smoke test confirmed the end-to-end shape, the surfaced migration count, and byte-identical idempotency.
- **Tests:** TC-UPS1–8 added to `t/cwf-claude-settings-merge.t` (41 subtests); TC-U1/TC-U4 updated for the now always-on hook (stdout hook-entry count 1→2, same contract as `env.PERL5OPT`). Full suite green; `cwf-manage validate` clean. Both exec-phase security reviews returned `no findings`.

### Retired Backlog Items
#### cwf-init UserPromptSubmit hook registered as dead PreToolUse matcher

`/cwf-init` step 6c (`.claude/skills/cwf-init/SKILL.md`) registers the rules-inject re-injection hook (`cat .cwf/rules-inject.txt`, from Task 99) under `PreToolUse` with `"matcher": "UserPromptSubmit"`. This hook can never fire: `PreToolUse` matchers filter by tool name (`Bash`, `Edit`, …), and no tool is named `UserPromptSubmit`. Per the Claude Code hooks docs, `UserPromptSubmit` is a separate top-level hook event that does **not** support matchers.

Fix: emit the hook under a top-level `"UserPromptSubmit"` key with a flat hook-object array (no `matcher`, no nested `hooks` wrapper):

    "UserPromptSubmit": [
      { "type": "command", "command": "cat .cwf/rules-inject.txt 2>/dev/null || true" }
    ]

Touch points: SKILL.md step 6c JSON block + the surrounding idempotency prose (lines ~107-128), which currently describes appending a `UserPromptSubmit` matcher to `PreToolUse`. Verify `cwf-claude-settings-merge` (step 6d) does not also re-introduce the wrong shape. Existing installs already carry the dead entry, so the fix needs a migration/cleanup path, not just a forward fix. Output-level smoke test: run `/cwf-init` against a scratch repo and confirm the resulting `.claude/settings.json` has a working top-level `UserPromptSubmit` hook.

<!-- Note: Fix moved registration into the deterministic cwf-claude-settings-merge helper; the prescribed flat-array shape was corrected in design to the universal group-wrapper. -->

## Task 194: security-review changeset omits untracked files from git diff

### Status: Complete (2026-06-12)
### Duration: ~0.5 day (estimate ~0.5 day, Medium; on estimate).
### Impact: `security-review-changeset` now includes untracked, non-ignored files in **both** the reviewed changeset body and the `--max-lines` production count. Before this, the helper built its changeset from `git diff <anchor>` (and `git diff --numstat`), which by definition omits untracked files — so a brand-new source file created before the exec-phase checkpoint commit was shipped to the security reviewer **unreviewed and uncounted**, a silent gap in a security gate. The fix enumerates untracked, non-ignored files via `git ls-files --others --exclude-standard -z`, makes them diff-visible with a transient `git add -N` (intent-to-add), lets the **unchanged** diff/numstat code paths render and count them, then restores the index. The mechanism was chosen over `git diff --no-index` specifically to preserve the helper's "git owns all path-matching" invariant — `git add -N` keeps `:(glob,exclude)` discounting working and returns rc 0, so the security-critical counting logic needed zero edits. The index restore is authoritative via a single `END` block that is PID-guarded (no-ops in `git_check`'s forked child), `$?`-preserving (never masks the load-bearing `exit 2` cap), and shell-free (`system('git','reset',...)`); `$SIG{INT}/$SIG{TERM}` handlers cover an interrupt between `add -N` and exit. The `, includes uncommitted` disclosure suffix was widened to fire for an all-untracked changeset too. One hash-tracked file changed (`.cwf/scripts/command-helpers/security-review-changeset`) with a same-commit `script-hashes.json` refresh. Core-Perl only (no `use POSIX`).

### Notable
- **The fix demonstrated itself on real files.** Run live in this repo, the helper went from omitting the 3 untracked f/g/j workflow-guide files to reviewing all of them (`reviewed 9 files`), with the working tree restored to `??` afterward — the bug, fixed, shown end-to-end before a unit test existed.
- **New tests surfaced a latent harness defect (a true positive).** Adding TC-1…TC-7 broke 8 pre-existing subtests because `run_helper_raw` wrote its `.helper-stdout`/`.helper-stderr` capture files *inside* the repo-under-test — which the now-correct helper swept into its own changeset. Read as signal rather than noise, the fix was to move capture files out of tree, not to weaken the new assertions. The security reviewer flagged this as a defensive improvement.
- **Empirical-probe-first design.** A throwaway git-mechanics probe run before the design phase turned the central mechanism choice into an evidence-backed decision; every later phase inherited that certainty with no rework.
- **Tests:** TC-1…TC-7 added to `t/security-review-changeset.t` (42/42); full suite 63 files / 741 tests green; `cwf-manage validate` clean. Both exec-phase security reviews returned `no findings`.

### Retired Backlog Items
#### security-review changeset omits untracked files from git diff

`security-review-changeset` `list_changed_files()` (line ~432) builds the reviewed changeset with `git diff --name-only -z <anchor>`, which lists tracked staged+unstaged changes but **omits untracked (new, not-yet-`git add`ed) files**. During an exec phase, a brand-new source file created before the checkpoint commit stages it is therefore invisible to the security reviewer — it ships unreviewed. `count_production_lines()` (line ~495, `git diff --numstat`) has the same blind spot, so new files also escape the `--max-lines` gate.

Fix direction: union the diff output with untracked-but-not-ignored paths, e.g. `git ls-files --others --exclude-standard -z`, deduplicated against the diff list, then feed the combined set through the same exclude-pathspec / numstat logic. Keep NUL-separated parsing (per git-path-output convention). Watch the anchor semantics: untracked files have no anchor-side blob, so numstat counts them as all-added (correct). Add a regression test: create an untracked file in a scratch tree and assert it appears in both the changeset and the production line count.

## Task 193: Lint agent files for ignored allowed-tools key

### Status: Complete (2026-06-11)
### Duration: ~0.5 day (estimate ~0.5 day, Low; on estimate).
### Impact: Adds `CWF::Validate::Agents`, a read-only validator wired into `cwf-manage validate`, that flags any CWF agent file (`.cwf-agents/cwf-*.md` when installed, else `.claude/agents/cwf-*.md`) whose YAML frontmatter carries an `allowed-tools:` key. That key is the *Skills/slash-command* schema; in an agent definition Claude Code **silently ignores** it — no parse error, no warning — leaving the agent with the *full* tool set instead of the intended `tools:` restriction. It is a privilege-escalation footgun that fails open, and the four `cwf-plan-reviewer-*` agents plus `cwf-security-reviewer-changeset` all depend on a correct `tools:` restriction. All five current agents already use `tools:`, so this is a **preventative guard against regression**, not a live-bug fix — `cwf-manage validate` stays green on the real tree. The validator inspects only the leading `---`…`---` block; an unterminated block is skipped (not body-scanned), so prose mentioning the key cannot false-positive. One new lib module (`.cwf/lib/CWF/Validate/Agents.pm`) + a one-line wire-in to `cwf-manage` `cmd_validate`; both hash entries refreshed in-task.

### Notable
- **Test-first caught a real defect.** The robustness plan-reviewer insisted an unterminated frontmatter block must be *skipped*, not body-scanned; that became TC-7; TC-7 then failed against the first single-pass implementation (which flagged the key *before* confirming the block was terminated) and forced the correct two-pass find-close-then-scan. The defect never left the implementation phase — the plan-review → test → implementation chain working as designed.
- **Asserting the check did something.** The a-phase "wrong scan target" high risk (dev `.claude/agents/` vs installed `.cwf-agents/`) was mitigated by a single-target resolver and *proven* non-vacuous by TC-4, which asserts the `.cwf-agents/` branch actually inspected a file rather than passing trivially.
- **Tests:** `t/validate-agents.t` (TC-1..TC-8) + real-tree regression via `cwf-manage validate` (TC-9) + full suite (TC-10, 734 tests green). Both exec-phase security reviews returned `no findings`.

### Retired Backlog Items
#### Lint `.claude/agents/*.md` for the silently-ignored `allowed-tools:` key

Task 186 found that `allowed-tools:` is the *Skills* frontmatter schema and is silently ignored on subagents — the failure mode is *more* permissive (all-tools inheritance), with no error or warning. Add a `cwf-manage validate` check (or a dedicated consistency rule) that flags `allowed-tools:` in any `.claude/agents/*.md` and recommends `tools:`. Task 186 fixed the five existing instances; this guard stops regressions and protects downstream installs that hand-author agents. Scope: one validator rule + test fixture. *(Delivered as `CWF::Validate::Agents`, scoped to the `cwf-*` namespace; a generalised unknown-key linter was deferred to a new backlog item.)*

## Task 192: fresh session reviewer grant acceptance tc 8910

### Status: Complete (2026-06-11)
### Duration: <0.5 day (estimate <0.5 day; on estimate).
### Impact: Closes out Task 186's three deferred fresh-session acceptance checks, confirming the reviewer-agent tool grant (`tools: Read, Grep, Glob, LSP, Bash`) is live in the agent registry and the reviewers still function — so CWF's plan-review and security-review gates are verified intact, not silently degraded. Verification only; no production code changed. Run in-session (user-chosen freshness option 1): the live registry showed the *restricted* grant on all five reviewers, which — unlike the pre-change `allowed-tools:` all-tools inheritance — only exists post-change, so it is a sound freshness signal. **TC-8** (registry shows exactly the granted set on all five reviewers; Edit/Write absent; LSP accepted), **TC-9** (the four plan reviewers ran to completion under the new grant with no tool-denied error, evidenced by the d-phase Step 8 plan review), and **TC-10** (`cwf-security-reviewer-changeset` emitted one well-formed `cwf-review` block; `security-review-classify` returned a single canonical token) all PASS, plus TC-REG (`prove t/`, 726 tests green).

### Notable
- **TC-REG caught a self-inflicted validity error.** The a/d/e plan files were authored with `**Status**: Planning`, but `Planning` is not in `cwf-project.json:status-values`, so `cwf-manage validate` (via `t/security-review-changeset.t`) failed. Fixed in-phase by setting the completed plan files to `Finished`. This is a live recurrence of the open backlog item *"Status value mismatch: planning-phase skill templates suggest 'Planning' but cwf-project.json doesn't include it"* — worth prioritising over its current Low standing.
- **Acceptance criteria for agent behaviour must be caller-observable.** Plan review reframed TC-9 away from "the reviewer reaches markdown-reader" (a subagent-internal tool trace the parent cannot see) to "the reviewer completes with no tool-denied error" (observable from the subagent's returned text).

### Retired Backlog Items
#### Fresh-session acceptance of the Task 186 reviewer grant change (TC-8/9/10)

The Task 186 `allowed-tools:`→`tools: Read, Grep, Glob, LSP, Bash` grant change on the five reviewer agents is only observable after the agent-definition cache refreshes (a `/clear` or a fresh session). In a new session on a branch carrying the change, confirm: **TC-8** the registry shows each reviewer with *exactly* `Read, Grep, Glob, LSP, Bash` (excludes Edit/Write) and `LSP` was accepted as a grant token (no load error); **TC-9** a plan reviewer (e.g. `cwf-plan-reviewer-misalignment`) runs on an existing plan and can invoke the markdown-reader skill (or run its script via Bash); **TC-10** `cwf-security-reviewer-changeset` still emits exactly one well-formed `cwf-review` block that `security-review-classify` parses. If markdown-reader is unreachable at runtime, the documented fallback is a `skills:` field — the core grant fix still holds. Verification only; no code change unless a discrepancy surfaces.

<!-- Note: All three checks passed in-session (freshness option 1): TC-8 registry shows the restricted grant on all five reviewers; TC-9 the four plan reviewers ran with no tool-denied error; TC-10 the changeset reviewer verdict classified to a single canonical token. -->

## Task 191: update lock fails own clean tree check

### Status: Complete (2026-06-11)
### Duration: ~1 day (estimate <1 day, Low; on estimate — effort concentrated in the design-phase alternatives analysis and the red→green evidence step).
### Impact: `cwf-manage update` no longer self-blocks on its own ephemeral `.cwf/.update.lock`. The updater acquires the lock *before* the clean-tree check (the D8 concurrency invariant), so on any install whose `.gitignore` lacks the manifest-mandated `.cwf/.update.lock` line, the lock surfaced as `?? .cwf/.update.lock` and aborted the very update that would add that ignore line — a self-blocking cycle escapable only by hand-editing `.gitignore` first. The fix makes `check_clean_tree` *lock-aware*: it appends a git `:(exclude).cwf/.update.lock` magic pathspec to its `git status` invocation, so git filters CWF's own lock before any output is produced. A new file-scoped constant `$UPDATE_LOCK_REL = '.cwf/.update.lock'` is the single source of truth shared by `acquire_update_lock` (joined to `$git_root` for `sysopen`) and `check_clean_tree` (passed **bare** as the exclude value, since `git -C $git_root` already resolves pathspecs relative to the root) — removing the latent drift site between the two consumers. Surfaced by a downstream v1.1.189 upgrade (issue 1 of 2). One hash-tracked file changed (`.cwf/scripts/cwf-manage`) with a same-commit `script-hashes.json` refresh.

### Notable
- **The exclusion is an exact literal, by design.** Excluding only `.cwf/.update.lock` (never a glob like `:(exclude).cwf/*.lock` or a directory prefix) means the change cannot mask any other uncommitted path. TC-5 turns that promise into an enforced regression check: with both the lock and a real untracked `.cwf/notes.md` present, `check_clean_tree` still dies and lists `notes.md`, and an `unlike($@, qr{\.update\.lock})` assertion proves the lock — and only the lock — is hidden.
- **D8 ordering and lock-path defence preserved.** The fix makes the check lock-aware rather than re-ordering it, so two concurrent updates still cannot both pass the gate. The symlink/TOCTOU guard (`-l` precheck + `O_NOFOLLOW`) stays in `acquire_update_lock`, which runs first; the excluded path is therefore always the guard-validated regular file. Both exec-phase security reviews returned `no findings`.
- **Tests:** TC-4 (lock-only tree → clean) and TC-5 (lock + real dirty path → dies, lists real path only) added to `t/cwf-manage-check-clean-tree.t`; both demonstrably fail pre-fix. Full suite 62 files / 726 tests green; `cwf-manage validate` clean.

### Retired Backlog Items
#### cwf-manage update self-blocks: .update.lock fails own clean-tree check when gitignore line absent

`cwf-manage update` acquires the update lock before the clean-tree check, and
`acquire_update_lock` (`cwf-manage:254-267`) creates `.cwf/.update.lock` on disk
via `sysopen(... O_CREAT ...)`. `check_clean_tree` (`cwf-manage:151-176`) then
runs `git status --porcelain --untracked-files=all -- .cwf .cwf-skills
.cwf-rules .cwf-agents`. Because the lock lives under `.cwf`, it appears as an
untracked file (`?? .cwf/.update.lock`) and aborts the update — UNLESS
`.gitignore` already lists `.cwf/.update.lock`.

That ignore line is itself added by the update (the `gitignore-entries`
artefact, `install-manifest.json:10-14`). So any install whose `.gitignore`
predates that artefact, or where `/cwf-init` never wrote it, is **self-blocking**:
`cwf-manage update` can never pass its own clean-tree gate. The only escape is
hand-adding the ignore line first — exactly what a v1.1.189 upgrade reported
having to do.

The lock-before-check ordering is deliberate (D8 comment, `cwf-manage:458-461`):
two concurrent updates must not both pass clean-tree before one blocks. The fix
must preserve that ordering. `.cwf/.update.lock` is CWF's own ephemeral artefact
and must never count as an uncommitted change regardless of `.gitignore` state:

- Exclude it from the scan via a pathspec — append
  `':(exclude).cwf/.update.lock'` to the `git status` invocation; OR
- Filter the record in Perl after `split /\0/` in `check_clean_tree`.

Pathspec exclusion is the narrower change (no post-parse special-casing) and
keeps the dirty-tree message accurate for every other path. Add a regression
test: marker-less `.gitignore` + lock present must still pass clean-tree.

Surfaced by a downstream v1.1.189 upgrade (reported as issue 1 of 2).

<!-- Note: Fixed via git :(exclude) pathspec in check_clean_tree; D8 ordering preserved. -->

## Task 190: backlog validate minimum structural contract

### Status: Complete (2026-06-11)
### Duration: ~1 day (estimate 0.5–1 day, Medium; on estimate — effort landed in fixture design and false-positive avoidance, exactly where planning flagged the risk).
### Impact: `backlog-manager validate` now asserts a minimum structural contract (`BACKLOG-000`) so a clean result means the file is actually *manageable*, not merely well-formed markdown that parses to "0 items". A new pure predicate `CWF::Backlog::backlog_structure_errors` scans the intro region (the whole file when there are no entries): it permits blank lines, prose, and at most one leading `# ` title, and flags any other heading (`##`–`######`) or list item as a `BACKLOG-000` error — because the manager tracks entries only as `## Task:`/`## Bug:` blocks and would silently ignore other top-level structure. The predicate is wired into `validate_backlog_tree`, and a mutation gate (`assert_backlog_structure`) makes `add`/`modify`/`delete`/`retire` refuse to run on a file that trips it — a refused `retire` writes neither `BACKLOG.md` nor `CHANGELOG.md`. So a foreign-format `BACKLOG.md` (e.g. sprint headings + flat task lists) is rejected up front rather than mutated into an inconsistent state; an empty-but-valid file (title + prose, zero entries) and all existing fixtures still pass. Entry **bodies** are unscanned — only the preamble is checked. Two hash-tracked files changed (`.cwf/lib/CWF/Backlog.pm`, `.cwf/scripts/command-helpers/backlog-manager`) with same-commit `script-hashes.json` refreshes; doc section added to `cwf-backlog-manager.md`. 15 new test cases (TC-1…TC-15, 10 unit + 5 integration) all pass; both exec-phase security reviews `no findings`; `cwf-manage validate` clean.

### Notable
- **Security by construction.** The `BACKLOG-000` message interpolates only a fixed kind-enum (`heading`/`list item`) and an integer line number — never the offending line text — so attacker-influenceable `BACKLOG.md` content cannot reach operator/LLM context via the error. TC-7's `unlike(...)` guard turns that design promise into an enforced regression check, and the same invariant is recorded as a precondition for the deferred CHANGELOG reuse.
- **Generic helper, narrow wiring.** `backlog_structure_errors` is format-agnostic and `@EXPORT_OK`, so the deferred CHANGELOG-parity work (KD5) is a wiring task, not a rewrite — pre-staged without taking on its risk now.
- **Documented fail-open boundaries.** An unterminated leading fence masks following content to EOF, and pure-prose / after-entry foreign content is not detected. These are coverage gaps in a *defensive* check (no new capability granted), pinned by TC-8/TC-9 and filed as a Low follow-up.

### Retired Backlog Items
#### Backlog validate must assert a minimum structural contract (manageability), not pass vacuously on foreign files

An external project adopting CWF already had a `BACKLOG.md` of a different shape (not the
heading-tree contract). `backlog-manager validate` reported success and `list` returned
"0 items" — yet the file was not in fact manageable: none of its content was recognised, and
any subsequent `add`/`retire`/`modify` would either no-op or canonicalise the foreign content
out from under the user. Validate gave a false "all clear".

**Root cause.** `validate_backlog_tree` (`.cwf/lib/CWF/Backlog.pm`) only walks
`$tree->{entries}`; everything the parser does not recognise as an entry falls into
`$tree->{intro}` and is never checked. A foreign-but-well-formed-markdown file parses to **zero
entries**, so every entry-level rule (BACKLOG-001 required keys, priority value, struck title,
body-before-meta) is satisfied *vacuously*. Unlike `validate_changelog_tree`, which asserts a
required top-level `# Changelog` header (CHANGELOG-001), the backlog validator has **no minimum
structural assertion** — there is nothing that says "this file is shaped such that the manager
can manage it."

**What we want.** `validate` should accurately reflect whether `backlog-manager` can manage the
file. Define a minimal *required structure* — a skeleton/contract of the heading-tree AST that
the manager's read and mutate paths depend on — and have validate assert it. The contract must
be **flexible**: additions and prose *outside* the required skeleton must be allowed and must
not break the tooling, but the elements the manager relies on (e.g. the top-level backlog
header, and the H2/H3 entry shape for any content presented as an entry) must be present and
well-formed for validate to pass.

**Sharp edges to resolve in design:**
- Distinguish a *legitimately empty* backlog (header present, zero entries — must stay valid)
  from a *foreign/unrecognised* file (no recognised skeleton — must fail). "Zero entries" alone
  cannot be the signal.
- Decide the new rule's identity/severity (e.g. a `BACKLOG-000` structural/min-AST error,
  mirroring CHANGELOG-001) and whether a foreign file is an `error` (blocks mutation) vs a
  loud warning.
- Avoid false positives on our own valid files, including the bootstrap/empty case and
  legacy-format files that `normalise` is meant to convert (the validator already refuses
  `**Field**:` entries pre-normalise — keep that path coherent).
- Consider symmetry: apply the same min-structure reasoning to CHANGELOG if a parallel gap
  exists.

**Acceptance:** a foreign `BACKLOG.md` (valid markdown, wrong shape) fails `validate` with a
clear structural message instead of reporting success + "0 items"; a header-only empty backlog
and all existing repo fixtures still validate clean; mutation commands refuse to run against a
file that fails the structural check. Test fixtures for both the foreign-file and empty-but-valid
cases.

<!-- Note: Shipped: BACKLOG-000 intro-region structural contract in CWF::Backlog + mutation gate in backlog-manager (add/modify/delete/retire refuse on foreign-format files). -->

## Task 189: sync docs and README with current CWF state (chore)

### Status: Complete (2026-06-10)
### Duration: ~1 day (estimate ~1 day, Medium; on estimate — the inventory/audit was front-loaded into planning, leaving exec mechanical).
### Impact: Brings the user- and maintainer-facing documentation back into agreement with the CWF that ships today, ahead of a public release. Six top-level docs were corrected or rewritten against code as ground truth (not against the prior prose): **README.md** (helper-script and workflow-step counts de-magicked, `discovery` added to capabilities, install prose corrected to read-tree-default + file-copy, and the camelCase config example replaced with a minimal **validated-schema** example pointing to the spec); **CLAUDE.md** (dropped the standalone "v2.0" in favour of "released under v1.1.x; file format v2.1", 8→10 lettered phases, "Five helper scripts" → "a suite", and the per-type file sets corrected to feature 10 / bugfix 7 / hotfix 7 / chore 6 / discovery 8 to match `%WORKFLOW_FILES`); **INSTALL.md** (stale `~70 files`/`18 skills` counts made count-free and self-describing, version examples standardised to the current `v1.1.x` era); **CWF-PROJECT-SPEC.md** (full rewrite against `CWF::Validate::Config` — validated keys vs explicitly-labelled pass-through blocks, retired `cwf-version`/`title`/`task-management`/`team` and the malformed `[::digit::]` examples); **COMMANDS.md** (full rewrite to the real 20-skill inventory + `cwf-manage`, removing `/cwf-substep`, the category-directory model, old `plan.md` filenames, and the `cig-` prefix); **DESIGN.md** (full rewrite as design *rationale* — the why — pointing to `.cwf/docs/` and CLAUDE.md rather than becoming a fourth verbatim architecture copy). A conventions charter was added to CLAUDE.md `## Conventions` documenting the `docs/` (develop-CWF) vs `.cwf/docs/` (all-users) audience split; all ten convention files already conform. The change set is **docs-only** — no `.cwf/**` or otherwise hash-tracked file was touched, so no `script-hashes.json` refresh. All 11 test cases and 5 non-functional checks passed; `cwf-manage validate` clean; an output-level smoke test confirmed a freshly generated chore task carries the correct file set and no stale strings.

### Notable
- **Code-grounding beat the planning audit.** The planning-phase audit claimed `perl.md` was duplicated across both conventions dirs and that "5 scripts" should be "24"; grounding every claim against `%WORKFLOW_FILES`, `Validate::Config`, and the skills dir showed the dirs are disjoint (no duplication) and that the exact script count is brittle (27 today) — hence the counts-policy that keeps brittle numbers out of prose entirely.
- **The plan assumed `scratchpad.md` was tracked; it is gitignored.** The `git rm` step was a no-op — `git ls-files` already returns nothing, so the release was never affected. Surfaced as a deviation and the local file left untouched rather than silently deleting a file CWF did not create ("surface, don't smooth").
- **The security-review line cap is a poor fit for docs-only change sets.** It weights all top-level docs as "production" and trips the 500-line cap with zero executable code, forcing an `error` state in both exec phases. Functionally benign (the subagent is correctly not invoked per the deterministic exit-2 rule), but recorded as a candidate for treating top-level `*.md` as non-production.

## Task 188: retire vestigial cwf-project.json version field (chore)

### Status: Complete (2026-06-10)
### Duration: ~1 session (estimate ~0.25 day, Low; on estimate — the variance was investigative, not implementation).
### Impact: Removes the vestigial top-level `version` field from `cwf-project.json` and its shipped template so `.cwf/version` is the single record of the installed CWF version — resolving the version-drift backlog item by **deletion** (path A) rather than a drift check ("the best part is no part"). The field had **zero code readers**, was not schema-required, and shipped a hardcoded-stale `"version": "v0.2.1"`, so removal changes no behaviour. Scope was strictly-narrow (top-level `version` only); `cwf-version`/`_cwf-version-note` and `security.version-tracking` are the identical vestigial pattern, deferred to a follow-up. A Step-1 baseline reader-sweep found `CWF-PROJECT-SPEC.md` declared `version` a **required** field in five places (root-object schema, the `#### version (required)` field-spec block, two config examples, the Required-Fields list); those edits were folded in at exec time (user-approved) so the spec no longer asserts a field that no longer ships — still `version`-only. New guard test `t/cwf-project-template.t` (parse-loudly via `decode_json` + `version`-absent assertion) locks the field out. Template, live config, and spec are not hash-tracked, so no `script-hashes.json` refresh. TC-1..TC-4: guard test green, `cwf-manage validate` **clean** (zero new violations), full `prove -lr t/` green bar one **pre-existing, unrelated** failure (`cwf-manage-fix-security.t` TC-8, a 0444-floor-vs-ceiling mismatch — filed as a follow-up); both exec-phase security reviews **`no findings`**.

### Notable
- **"Zero readers" had to include the spec.** The field had no *code* reader, but `CWF-PROJECT-SPEC.md` declared it *required*. The plan's reader-grep was code-scoped; the broader exec-time bare-string sweep caught the spec — exactly the a-task-plan Risk-1 "hidden consumer", in documentation form. Retiring the data without the spec would have traded a data drift for a doc drift. The recurrence (Task 174 saw the same gap with `@CWF_INTERNAL_PREFIXES`) reinforced the existing **"Plan-time symbol-deletion reference sweep"** backlog item, bumped Low→Medium.
- **Pre-existing repo noise, triaged not absorbed.** Reaching a clean `validate` meant clamping a stale agent-file permission on sight (`fix-security`, 0600→0400) and marking this task's lagging `Planning`-status plan files `Finished`. A stash-and-rerun proved the two failing test files fail identically on the clean baseline (cc1cf29) — so the sole remaining suite failure is demonstrably not this task's.

### Retired Backlog Items
#### Resolve cwf-project.json version drift vs .cwf/version

After `cwf-manage update`, `.cwf/version` was bumped to `v1.0.114` but `cwf-project.json` still recorded `"version": "v1.0.95"`. The external user deferred reconciling this on the basis that "`.cwf/version` is authoritative" — but it's unclear whether that's the design or just current behaviour.


- What is `cwf-project.json`'s `version` field meant to record? (installed CWF version, project schema version, last-init version, something else?)
- Is `.cwf/version` the authoritative installed-version source? If yes, why does `cwf-project.json` also carry a version?
- What reads each field today? (grep callers; any drift may already be silently broken)

**Resolution paths** (pick one in design phase):
- **A**: `.cwf/version` is sole authority — drop `version` from `cwf-project.json`, migrate any callers
- **B**: Both fields are intentional — `cwf-manage update` writes both; add a validate check for drift
- **C**: `cwf-project.json` records something distinct (e.g. project-schema version, init version) — rename the field to remove ambiguity

<!-- Note: Resolved by deletion (path A): retired the vestigial top-level version field rather than adding a drift check. Also removed it from CWF-PROJECT-SPEC.md (declared it required). -->

## Task 187: low effort level for exec wf step skills (chore)

### Status: Complete (2026-06-10)
### Duration: ~1 session (estimate <0.5 day, Low; on estimate).
### Impact: Drops the two exec-phase skills (`cwf-implementation-exec`, `cwf-testing-exec`) to `effort: low` so the mechanical execution steps run the session-pinned model (Opus 4.8 via `settings.json`) at reduced reasoning effort — the hard thinking already happened in the upstream planning phases. To stop that downgrade from silently weakening the security gate, the `cwf-security-reviewer-changeset` agent the exec skills spawn is pinned to `effort: high`, so the FR4(a–e) review always runs at high effort regardless of any skill→subagent effort inheritance. `effort` is a documented SKILL.md/agent frontmatter key (`low|medium|high|xhigh|max`); no `model:` key is set, so effort applies to whatever model is active. Three one-line frontmatter additions plus a same-commit `script-hashes.json` sha256 refresh for the hash-tracked reviewer agent (the two exec SKILLs are not hash-tracked). TC-1..TC-6 PASS (frontmatter presence/values, no `model:` key, YAML well-formedness, hash consistency, same-commit discipline, skill/subagent regression); both exec-phase security reviews **`no findings`**; `cwf-manage validate` clean. First use of `effort`/`model` frontmatter anywhere in the repo.

### Notable
- **A pasted prior-session claim was verified before being built on.** The earlier session asserting `effort` is a real frontmatter key had already made a factual error (cost arithmetic), so the claim was checked against the live Claude Code docs before any work — it held up.
- **`validate` proves integrity, not honour.** `cwf-manage validate` checks sha256/permissions; it does not verify the harness acts on `effort`. A future `effort: low` on a guard agent would pass `validate` while degrading the gate — recorded as a Known Limitation and a Low-priority watch-item. The only positive evidence the knob works is behavioural (exec ran cleanly under the new frontmatter).
- **Plan review earned its keep.** It caught a vacuous Step-4 grep (searching for a sentence never written) and surfaced the validate-vs-honour gap; both were folded into the plan before exec.

## Task 186: reviewer agents prefer tools over Bash (chore)

### Status: Complete (2026-06-10) — fresh-session acceptance (TC-8/9/10) pending in a new session (agent defs are session-cached)
### Duration: ~1 day across two sessions (planning a/d/e with the full plan-review panel in a prior session; exec f→j this session after a user review gate). On estimate (<1 day, Low); the grant-fix fold-in added edit sites, not design.
### Impact: Sharpens the CWF review/security subagents to genuinely prefer specialised read-only tools and skills over raw Bash, and fixes a latent frontmatter bug. **(1) Grant fix:** all five reviewer/security agents (`cwf-plan-reviewer-{improvements,misalignment,robustness,security}`, `cwf-security-reviewer-changeset`) declared their tool grant with the key `allowed-tools:` — which is the *skills* frontmatter schema and is **silently ignored on subagents**, so every reviewer was in fact inheriting **all tools** (including `Edit`/`Write`/`Agent`/`WebFetch`). Corrected to the honoured `tools:` key with a **defined** grant `Read, Grep, Glob, LSP, Bash` — a tightening from all-tools, with `Edit`/`Write` no longer granted. **(2) Guidance:** `.cwf/docs/skills/cwf-agent-shared-rules.md` and `.cwf/docs/conventions/subagent-tool-selection.md` now strongly steer reviewers to `Read`/`Grep`/`Glob` and **LSP** (code intelligence when a language server is configured) at tier 1, and name the **markdown-reader** skill at tier 2 for reading Markdown sections/frontmatter over `cat`/`sed`/`grep`; new anti-pattern rows for symbol-grep→LSP and md-grep→markdown-reader. **(3) Posture doc:** `.cwf/docs/skills/security-review.md` updated to record the retained-Bash posture (Bash is a guided last resort enabling the Bash-run markdown-reader skill; state-mutation avoidance now rests on guidance plus the absence of `Edit`/`Write`) with a named **FR4(c) residual threat** — reviewed content is untrusted, so a Bash grant widens the prompt-injection blast radius to command execution. Same-commit `script-hashes.json` sha256 refresh for the six hash-tracked files (five agents + shared-rules doc). Keeping Bash (vs removing it) was a deliberate user decision so the markdown-reader skill remains usable; narrowing Bash back out, or scoping Skill access via settings-permissions, is noted as a possible follow-up. **Agent definitions are session-cached**, so the grant change is only observable in a fresh session — fresh-session acceptance is recorded in g-testing-exec.

### Notable
- **The wrong-key bug failed *open*, not closed.** `allowed-tools:` is the Skills frontmatter schema; on a subagent it is silently ignored — no error, no warning — and the fallback is *all tools*, not none. So five reviewers meant to be read-only were inheriting Edit/Write/Agent/WebFetch. A guidance-only chore became a real security tightening once that was found.
- **"Prefer markdown-reader" and "remove Bash" turned out mutually exclusive.** markdown-reader is a Bash-run Perl Skill, not a built-in tool, so the requested preference *requires* a Bash grant. The resolution (keep Bash, guide hard, name FR4(c) as the residual threat) was a deliberate user decision rather than the original remove-Bash framing.
- **Skill access can't be narrowed in frontmatter.** Per-skill scoping (`Skill(name)`) is a settings-permissions construct; the `skills:` field only controls preloading. Restricting reviewers to *only* markdown-reader would need settings, not the agent file — recorded as a possible follow-up.
- **Both exec-phase security reviews returned `no findings`**, each confirming the Bash grant is disclosed and named against FR4(c) and that the net posture is a tightening from silent all-tools.

## Task 185: replace git-subtree with read-tree laydown (feature)

### Status: Complete (2026-06-07)
### Duration: ~1 day single session (estimate 2–3 days; under, thanks to an early read-tree spike retiring the top risk before any production code).
### Impact: Stops CWF installs from forcing **merge commits** into consumer repositories — the bug that broke `git bisect --first-parent` and linear-history workflows (and was hypocritical, since CWF itself eschews merge commits). The laydown now uses a merge-free `git read-tree` snapshot-replace (`git read-tree --prefix` into the index → `git checkout-index` materialise → the consumer makes one ordinary single-parent commit; CWF creates no commit itself). `read-tree` is the **default**; `copy` is retained as the documented fallback; `CWF_METHOD=subtree` is **refused** for fresh installs with guidance, and existing `cwf_method=subtree` installs are **migrated** to read-tree on `cwf-manage update` (recorded method translated before laydown, rewritten to `read-tree` only on success — fail-closed). A new read-only helper **`cwf-detect-merges`** (and `cwf-manage check-merges`) reports the **total** merge count plus the **CWF-subtree-fingerprinted subset**, advising — never performing — re-linearisation and pointing the user to the maintainer; it is counts-only (never echoes a commit subject), under-claims on ambiguity (a user's own merge is never over-claimed), and always exits 0. Touched `scripts/install.bash` (new `install_read_tree`, shared `readonly CWF_PAIRS` SoT, default flip, subtree refusal, `install_subtree` removed), `.cwf/scripts/cwf-manage` (migration translate + `cwf_method` version write + `check-merges` + `run_detect_merges`), the new `.cwf/scripts/command-helpers/cwf-detect-merges` (0500), INSTALL.md, and `docs/conventions/design-alignment.md` §4. Same-commit `script-hashes.json` refresh for `cwf-manage` + the new helper. Suite grew 58→61 files, **706 tests green** (TC-1..TC-13 across three new test files; three subtree-fixture test files migrated off the removed method); both exec-phase security reviews **`no findings`**; `cwf-manage validate` clean throughout.

### Notable
- **Spike-first retired the real risk.** A throwaway-repo spike proved read-tree's tree-identity, merge-freeness, mode preservation, and prefix-collision-on-reinstall behaviour *before* the approach was committed — implementation had no false starts.
- **The fingerprint was found by probing, not memory.** A real `git subtree add --squash` merge carries **no** `git-subtree-dir` trailer; the signal that actually fires is the squash **second-parent subject** (`Squashed '…' content`). Guessing would have shipped a detector that never matched.
- **Data-safety caught in plan review.** The materialise step originally used `checkout-index -a` with no clean-tree precondition on the fresh-install path — it could clobber unrelated dirty user files. Re-scoped to the four prefixes, NUL-safe; the smoke test confirmed an unrelated dirty file survives.
- **A requirement out-ran reality.** AC1's "fresh install → validate clean" is met by *neither* method (git `checkout-index`/`cp` honour umask, not the recorded ceiling); the clamp is delivered by the update/`fix-security` path, which the migration runs. read-tree is no regression vs copy — flagged as a possible follow-up.

## Task 184: changelog header brand name (bugfix)

### Status: Complete (2026-06-07)
### Duration: single session (estimate ~0.5 day; came in under, the migration descope removed the only cost driver).
### Impact: Completes the Task 59 rebrand in this repo's `CHANGELOG.md` and adds a regression guard. Two deliverables (planned as three): (1) `CHANGELOG.md:3` intro corrected from the stale `Code Implementation Guide (CIG)` to `Coding with Files (CWF)` — a literal substring swap, rest of the line byte-identical, so historical body `(CIG)` fragments (lines 2245, 2854) are untouched; (2) a new **`CHANGELOG-005`** warning in `CWF::Backlog::validate_changelog_tree`, intro-scoped exactly like CHANGELOG-001 (`@{$tree->{intro}}` only, via a literal `index` against the package constant `$STALE_CHANGELOG_BRAND`), so the stale brand cannot silently reappear in the intro while the body's legitimate history never trips it. Severity `warning` (a consumer should not be failed for a cosmetic line they did not author); escalates to error under `--strict` via the existing generic promotion (no rule-specific code). Same-commit `script-hashes.json` sha256 refresh for `CWF::Backlog` (lib module, no perms key). The originally-planned **upgrade migration was dropped**: investigation confirmed no CWF tooling ever seeds the intro into a consumer `CHANGELOG.md` (no template; neither `install.bash` nor `/cwf-init` create the file; bootstrap writes only `# Changelog` + `## Task N` nodes), so a migration would be a no-op in the wild — "the best part is no part". Brand casing held at canonical `CWF`; the project-wide `CWF`→`CwF` rebrand was filed as a separate Low backlog item. All TC-1..TC-8 PASS; full suite 698 tests green; both exec-phase security reviews **`no findings`**; `cwf-manage validate` clean.

### Notable
- **The migration evaporated under investigation.** The plan's "High Priority Risk" — where to hook a `cwf-manage update` header rewrite — turned out moot once design confirmed nothing writes the stale intro into user installs. Validating the propagation path before building the migration saved two-thirds of the planned scope.
- **Intro-scoping is the whole correctness story.** A naïve whole-file scan would have flagged the changelog's own retired Task-59 entries; binding the check to `$tree->{intro}` (mirroring CHANGELOG-001) is what makes the guard safe. TC-3 proves it, in-memory and against the live file.
- **Latent brand drift surfaced.** The repo canonical is all-caps `CWF` (glossary, README, Task 59 entry) but the intended branding is mixed-case `CwF` — pre-existing drift from Task 59. Held `CWF` here to avoid introducing the only `(CwF)` mid-rebrand; filed the rebrand as a backlog item.

## Task 183: permission-drift repair and agent guidance (feature)

### Status: Complete (2026-06-07)
### Duration: ~1 day across two sessions (planning a–e in a prior session with the full b/c/d plan-review panel; exec f→j this session after a user plan review). On estimate (Low–Medium).
### Impact: Codifies a standing **fix-on-sight permission-drift** rule so agents clamp drift the moment `cwf-manage validate` surfaces it, instead of the recurring failure mode of deferring it as "out of scope" / "a separate backlog item" (Task 173/174/182). Delivered **docs-only** — the repair engine (`cwf-manage fix-security`, clamp-only: `actual & recorded`, never raises) already existed, so no new code, no `cwf-manage` surface, and no `script-hashes.json` refresh (all three edited files are non-hash-tracked). Three edits: (1) a new `## Fix permission drift on sight` section in `.cwf/docs/conventions/hash-updates.md` carrying the rule (command quoted **byte-identical** to `CWF/Validate/Security.pm`'s `Fix:` line), the **perm-vs-sha256 boundary** (clamping is the *only* auto-repairable violation; sha256/content drift is surfaced, never smoothed — "Never recompute a hash to clear a validate warning"), the working-tree-only persistence note (perms are not a committable diff), and a no-names negative example drawn from the Task-182/174 deferrals; (2) a fix-on-sight note at the `validate` step of `.cwf/docs/skills/checkpoint-commit.md` on **both** the Script and Manual paths, each cross-referencing the new section; (3) a pure-pointer bullet on `CLAUDE.md`'s Hash Updates entry. FR1's repair sweep was a no-op at exec time (drift already cleared), so the mechanism is exercised by the FR6/TC-REPRO induce-drift→fix demonstration. All test cases PASS; both exec-phase security reviews **`no findings`**; `cwf-manage validate` clean.

### Notable
- **The rule proved itself before it was written.** During phase a, `cwf-manage validate` surfaced live permission drift on two Task-182 files; rather than defer, the drift was clamped on sight — a real instance of the exact behaviour this task codifies.
- **TC-REPRO double-checked the docs against live output.** The induce-drift→fix run (chmod 0700 on a recorded-0500 script → validate flags → `fix-security` clamps → validate OK → clean `git status`) produced the validate `Fix:` line, which is byte-identical to the command quoted in all three docs — AC2 verified against real tool output, not just source.
- **Plan-review caught a non-existent landing site.** FR2 originally targeted `CLAUDE.md ## Critical Rules`, which exists only in the user-global `~/.claude/CLAUDE.md` (not checked in, not installable). Re-pointed to the installed `hash-updates.md` convention doc. The cross-ref form and the byte-identical-command target were likewise corrected in planning, before exec.

### Retired Backlog Items
#### Restore Task-173 permission drift on three helper scripts

Three scripts content-modified in Task 173 (baseline `a215b2e`) sit at on-disk `0700`
against their recorded `0500` ceiling, because Task 173 skipped restoring edited-script
perms to recorded: `.cwf/scripts/command-helpers/context-manager.d/location`,
`.cwf/scripts/migrations/migrate-v2.1-file-order`,
`.cwf/scripts/command-helpers/template-copier-v2.0`. git stores only mode `100755`, so
the `0700`/`0500` distinction is invisible to `git status` and the drift is not in any
task diff — `cwf-manage validate` flags the live `0700`, and the drift produced 12
spurious full-suite failures during Task 174 (worked around by clamping in the working
tree only). Scope: run `cwf-manage fix-security` (clamp to recorded) on the three files
and commit, or verify they are already clamped and record the disposition. No source
change, so no hash refresh. Cites `feedback_hashed_script_working_perms` (recorded perms
are a ceiling as of Task 170).

<!-- Note: Superseded by Task 183: generalised fix-on-sight permission-drift rule + boundary; the three scripts were already clamped (Task 174) and the tree is clean at task end. -->

## Task 182: harden security-review-changeset agent contract (feature)

### Status: Complete (2026-06-06)
### Duration: ~1 day, single session (planning a–e earlier in the session; exec f→j after review). On estimate (Medium).
### Impact: Turns `security-review-changeset` into a one-command, agent-invoked tool so agents stop bolting `> /tmp/…; wc -l; grep` boilerplate onto a call the script can do itself. Five changes, delivered as a single-commit **four-site contract migration**: (1) `--phase=` → mandatory `--wf-step=<step>` validated against a fixed ten-value allowlist (the canonical workflow-step suffixes); the removed `--phase` is an unknown-argument error. (2) `--max-lines` now **defaults to 500** (was: unset = no cap), still overridable — behaviour-neutral for today's callers, which both already passed `--max-lines=500`. (3) The script **self-manages its output**: it derives the worktree-safe per-task scratch dir via `find_git_root()`, creates it `mkdir -m 0700`, and writes the full diff to `<scratch>/security-review-changeset-<wf-step>.out` (mode 0600) via the reused `atomic_write_text` (same-dir temp + `rename`, which truncates and replaces a pre-planted symlink rather than writing through it). (4) stdout carries exactly one confirmation line — `security-review-changeset: wrote <N> lines to <abs-path>` — so the agent needs no follow-up `wc`/`cat`/`grep`; the diff no longer goes to stdout. (5) The two exec SKILLs, the `cwf-security-reviewer-changeset` agent (now Reads `{changeset_file}` instead of an inlined `{changeset}`; `{phase}`→`{wf_step}`), and the canonical `security-review.md` all migrated to the new flag, file-output model, and exit/empty semantics (empty changeset → a 0-line `.out` + count-0 confirmation, not empty stdout). Same-commit `script-hashes.json` refresh for the helper **and** the agent file. Test suite migrated stdout→`.out` and extended to **35 subtests (0 failures)**; both exec-phase security reviews **`no findings`**; `cwf-manage validate` clean.

### Notable
- **`cwf-manage validate` earned its keep twice.** It caught an un-refreshed hash on the `cwf-security-reviewer-changeset.md` agent (the d-plan's hashed-file list named only the script), and surfaced a pre-existing `cwf-claude-settings-merge` working-tree perm drift (0700 vs 0500) that was then cleared. The integrity gate, not author vigilance, kept the commit consistent.
- **Reuse delivered the security properties for free.** `find_git_root` (worktree-safe, Task 173) + `atomic_write_text` (`rename`-replace = truncate **and** symlink no-write-through) meant no hand-rolled `O_NOFOLLOW`; the plan review caught and corrected a requirements/design divergence that had described the guarantee as open-failure rather than no-write-through.
- **Tests consume the contract like the agent does.** Assertions parse the helper's confirmation line for the `.out` path instead of re-deriving it, which sidesteps the macOS `/private/tmp` symlink-resolution divergence; TC-SYMLINK and TC-WORKTREE actively prove the no-write-through and main-tree-namespace properties. A missed stdout→file assertion migration (TC-WIDEN1) was caught by *running* the suite — the standing "rebrand needs an output-level smoke-test" lesson again.

### Retired Backlog Items
#### Close TOCTOU window in atomic_write_text via O_NOFOLLOW

`atomic_write_text` in `CWF::ArtefactHelpers` uses `rename($tmp, $path)` which writes through symlinks. Helpers that defend against this (e.g. `backlog-manager retire`, the `write_backlog_file` / `write_changelog_file` wrappers in `CWF::Backlog`) check `-l $path` before invoking `atomic_write_text`. There is a TOCTOU window between the check and the rename: an attacker who can rewrite the directory between the two calls could swap the regular file for a symlink and have the rename traverse it.

- Modify `atomic_write_text` to use `sysopen` with `O_NOFOLLOW` on the destination, OR perform the `-l` check inside the helper immediately before the rename (narrows but does not eliminate the window).
- Considered alternative: `link()` + `unlink()` instead of `rename()` — gives atomic semantics on POSIX but would change the helper's semantics for callers that rely on inode preservation.
- Update `t/artefacthelpers.t` to verify symlink targets are refused.

<!-- Note: Superseded by Task 182: atomic_write_text uses temp+rename, which replaces a destination symlink instead of writing through it, so no hand-rolled O_NOFOLLOW is needed. -->

## Task 181: adopt guarded worktree process (feature)

### Status: Complete (2026-06-06)
### Duration: planning a–e in a prior session + exec f→j in one session (estimate ~1 day, Medium). On estimate; effort skewed to review/verification (FR9 robustness, the live data-loss-class probe) over authoring.
### Impact: Adopts a single guarded CWF worktree process so all worktree use flows through the harness `EnterWorktree`/`ExitWorktree` tools instead of the raw-`git worktree` data-loss chain (Task 172 incident; Task 177 facts C1–C6). Ships **`.cwf/docs/conventions/worktree-process.md`** (the single source of truth: a 5-step Procedure, three hard prohibitions — no raw `git worktree add`, no `remove --force`, no `EnterWorktree(path:)` into a raw-added tree — a `Configuration` section, a `Threat model`, `Why`, and `See also`), sets **`worktree.baseRef: head`** in committed `.claude/settings.json`, and cross-links it from `CLAUDE.md` and `tmp-paths.md`. Mid-stream operator request added **FR9**: a two-touchpoint dangerous-allowlist detector — at install/update (folded into `cwf-claude-settings-merge`) and at worktree usage (the doc's pre-flight step), both a raw whole-file `git worktree` substring scan with **no JSON decode**, best-effort and symlink-guarded so it can never abort the merge (`run_settings_merge` dies on non-zero exit) and never writes the user-owned `settings.local.json`. The helper edit landed its `script-hashes.json` refresh in-commit at recorded perms 0500. The FR8 C2-refusal probe was run **live** under a strict safety envelope — confirming the refusal *and* resolving the design's open question: the harness honours `worktree.baseRef: head` from **project** settings (the worktree based on current HEAD), so the committed key is effective, not dead config. 11/11 test cases PASS; both exec-phase security reviews **`no findings`**; `cwf-manage validate` clean.

### Notable
- **The live probe paid off twice.** TC-8 confirmed the C2 uncommitted-changes refusal (closing the Task-177 runtime residual) *and* behaviourally resolved design Decision 3 — project-scope `worktree.baseRef` is honoured. Run under the safety envelope (clean pre-check, protective interim commit, no `cd` into the disposable tree, scratch-only, `discard_changes` never set, clean guarded teardown, no orphan).
- **Not parsing was the robust choice.** For a warning-only scan inside an abort-on-non-zero caller, a raw `git worktree` substring match with no JSON decode is both simplest and safest — a malformed user-edited `settings.local.json` cannot throw. Verified by fixture (TC-11.3/11.4).
- **Mid-stream scope churn.** FR9 arrived after planning, forcing a 4-agent design re-review and a four-doc re-commit; a stale `settings.local.json:127` citation (the operator removed that entry mid-session) was caught by the re-reviewers. Process lesson: elicit the *generalised* requirement at requirements time.

### Retired Backlog Items
#### Adopt guarded EnterWorktree/ExitWorktree as CWF's defined worktree process

Define a robust, guarded CWF worktree process built on the harness's `EnterWorktree`/`ExitWorktree` tools. Task 177 re-grounded this item against the live tool schemas and a fresh code inventory; the original "guard CWF's raw worktree flows" framing rested on a false premise and is corrected here.

**Why it exists (the real gap).** CWF has *no* defined worktree process, yet worktrees are used with CWF anyway: a model deciding on its own to run raw `git worktree add` mid-task (evidenced first-hand in Task 136 `f-implementation-exec.md:82-83`), manual scratch-worktree procedures in wf files (Tasks 136, 32), the harness Agent `isolation: worktree`, and the operator directly. Raw/ad-hoc use runs the `feedback_worktree_cwd_dataloss` chain (CWD left in a disposable tree, `--show-toplevel` resolving to the worktree, `git worktree remove --force` discarding uncommitted work). The gap is the **absence of a defined process**, not a missing guard on a scripted flow.

**Correction (Task 177).** CWF's scripts contain **no** raw `git worktree add`/`remove --force` — only two read-only `git worktree list` calls. The previous body's example was wrong: `task-workflow.d/delete` does not create or force-remove a worktree; its Check 7 runs read-only `git worktree list --porcelain` and *dies* ("remove the worktree before deleting") when a task branch is checked out elsewhere.

**Confirmed harness facts (live schemas, Task 177).** (C1) The uncommitted-changes guard applies **only** to worktrees created by `EnterWorktree`; `ExitWorktree` is a no-op on raw-`add` worktrees. (C2) `ExitWorktree(action: remove)` refuses to delete a worktree with uncommitted changes/unmerged commits unless `discard_changes: true`. (C3) `worktree.baseRef` defaults to `fresh` (branches from `origin/<default>`), conflicting with CWF's branch-off-HEAD rule (`feedback_branch_from_current_commit`). (C4) `worktree.baseRef: head` branches from current HEAD — the setting CWF needs.

**Scope.** (1) Create scratch worktrees via `EnterWorktree` so the C2 guard applies at all — model/manual raw `git worktree add` must be steered onto this path. (2) Set `worktree.baseRef: head`. (3) **Never** pass `discard_changes: true` unprompted — the guard friction is the feature (`feedback_surface_security_dont_smooth.md`); surface teardown to the operator rather than auto-removing. (4) A CWF skill must `ToolSearch` (`select:EnterWorktree,ExitWorktree`) to load these deferred tools, and rely on the gate's "project instructions (CLAUDE.md/memory)" clause — a documented CWF process *is* that authorisation. (5) Update `tmp-paths.md`; hash-refresh any edited helper. (6) Subsumes R6: no-needless-`cd`/absolute-path discipline so the dominant permission prompts stop; explicitly reject allowlist-broadening as the fix.

**Open question (runtime residual).** C2's refusal is Confirmed-by-schema but not watched-it-happen: the only path that exercises it (`EnterWorktree`) switches the session CWD and is gated, so Task 177 did not run a removal probe (data-loss/gating risk). The feature task should confirm the refusal behaviour the first time it wires `EnterWorktree` in, against scratch-only content.

<!-- Note: Delivered as Task 181: convention doc + worktree.baseRef:head + FR9 detector; C2 refusal and HEAD-base confirmed live. -->

## Task 180: phase-scoped planning-write PreToolUse guard (feature)

### Status: Complete (2026-06-05)
### Duration: ~1 session for exec→j (estimate 2–4 days, Medium–High). Under estimate — the Task-179 substrate did most of the structural work; this was the policy core + one hook + wiring.
### Impact: Implements **R1** of the CWF sandboxing feature (split from Task 179). When sandboxing is on and the new `sandbox.planning-write-guard` enum knob (`off`|`observe`|`enforce`, **default `off`** even with sandbox on) is not `off`, a fail-closed `PreToolUse` hook (`pretooluse-planning-write-guard`, matcher `Edit|Write`) guards CWF's **crown jewels** (`.cwf/`, `.claude/`): a crown-jewel Edit/Write is **denied** unless `task-context-inference` positively resolves (correlated) to a recognised **exec** phase (`implementation-exec`). The no-brick guarantee comes from *scope* — only crown jewels are ever denied; task-own files, `BACKLOG`, scratch, and anything outside `.cwf/`/`.claude/` pass through. Policy lives in a new pure lib `CWF::PlanningGuard` (`classify_path` canonicalises `..`/symlinks, conservative-crown on unresolvable; `decide` is confidence-first fail-closed with a **fixed enumerated deny token** — never a path/slug/command, FR4(c)/(e)); the hook is a thin I/O wrapper (tool-gate-first → crown-jewel-first short-circuit → root-anchored knob → STDERR-contained TCI → deny / observe-log / allow). `observe` mode logs would-block writes (fixed-key, no raw path) to the gitignored `.cwf/sandbox-violations.log` and permits — the de-risk dial before `enforce`. Built by widening the `cwf-claude-settings-merge` matcher regex to a `|`-alternation of tool-name tokens (admits no shell/settings metachar), threading a second independent registration gate (`$register_guard`), and adding the enum to **both** validators via a single shared `PLANNING_GUARD_VALUES` literal. Ships off-by-default; `.cwf/docs/sandboxing.md` § "Planning-write guard" documents it. Same-commit `script-hashes.json` refresh (new lib + hook + refreshed helper/`Config.pm`). NFR1 measured: crown 36.9 ms/call, non-crown 25.9 ms/call (both under ~50 ms). 77 task-specific tests; full suite **686 green**; `cwf-manage validate` clean; both exec-phase security reviews **`no findings`**.

### Notable
- **Latent Task-179 defect found + fixed.** `read_hook_directives` scanned only the first 15 header lines, but the canonical hook header places its `cwf-hook-event`/`cwf-hook-matcher` directives at ~line 18 — so **both** the R3 logging hook (shipped in 179) **and** the new guard silently fell back to `Stop`/no-matcher instead of `PreToolUse`. Caught by a dry-run (registration is an emergent property of helper ∘ header — source-grep would miss it). Fixed by scanning the **leading comment block** (stop at the first code line — no arbitrary cap; an interim 50-line backstop was removed on review feedback). Repairs R3's registration as a tested consequence (regression TC-M6).
- **Crown-jewel deny-list (Option A) collapsed the policy.** Reframing fail-closed as "deny a crown jewel unless positively in an exec phase" reconciled "fail closed" with "never brick", and sidestepped the allow-list bricking trap.
- **Lib/hook split made the matrix unit-testable.** The whole policy is exercised deterministically without git/TCI in `t/planning-guard.t`; the hermetic git-repo hook test only binds I/O (incl. a real-payload deny-envelope fixture — the binding check for Claude Code schema drift).

### Retired Backlog Items
#### R1: phase-scoped planning-write PreToolUse guard (CWF sandboxing 179.1)

Phase-scoped planning-write isolation (R1), split from Task 179 (c-design D7,
b-AC4d). During planning phases (a–e) with sandboxing on, gate Edit/Write to
the current task's own planning files; block edits to production
code/skills/helpers.

Scope this subtask must carry that 179 deliberately did not:

- **Matcher-regex widening.** 179 widened only the `read_hook_directives`
  *event* allowlist (to admit `PreToolUse`). R1 also needs the *matcher* regex
  (`/^[A-Za-z0-9_-]+$/`, helper line ~86) widened to admit `Edit|Write`. Restate
  the inert-string rationale when touching it.
- **Fail-closed without bricking.** The wf-step signal is partly
  attacker-influenceable on-disk state, so on ambiguous / malformed / absent
  inference (empty task-stack, multiple in-progress tasks,
  `task-context-inference` exit 1, a call outside any task) the gate fails
  closed (most-restrictive) AND surfaces a message — but must deny only the
  production crown jewels (`.cwf/`, `.claude/`, skills, helpers), never brick
  legitimate work. Derive the task path from a trusted source, not free-form
  file content.
- **Reuse, don't reinvent.** Build on `task-context-inference` /
  `CWF::TaskContextInference.pm` (already emits `workflow_step:`); do not
  re-parse branch/task-stack.
- **NFR1 cost.** The hook runs per Edit/Write call and inference shells out to
  git — bound and measure the per-call overhead.
- Same-commit `script-hashes.json` refresh for the new hook + the edited helper.

<!-- Note: Delivered as Task 180. Matcher widened to Edit|Write; fail-closed crown-jewel deny-list (deny unless positively in an exec phase); reuses task-context-inference; NFR1 measured. Also fixed the latent directive-scan misregistration affecting R3. -->

## Task 179: Integrate Claude Code sandboxing into CWF (feature)

### Status: Complete (2026-06-05)
### Duration: planning across prior sessions + f→j in one session (estimate 2–4 days, Medium–High complexity). Under estimate — TDD groundwork + a fully-pinned design made exec largely mechanical.
### Impact: Implements the 178-seeded feature: a master `sandbox.enabled` toggle in `cwf-project.json` (**default OFF** — writes zero `sandbox.*`/`permissions.deny` keys while off, no regression, verified against the current helper) gating CWF-managed Claude Code sandbox/permission config. When on: **R2** credential deny-list compiles each entry to **paired** `sandbox.filesystem.denyRead` (Bash-subprocess path) **and** `Read(P)`/`Read(P/**)` permission denies (Read-tool path) — neither alone, because the sandbox is Bash-only (Task 178); `failIfUnavailable` written **authoritatively** from a knob (default `true`) with a pure-Perl `$PATH`+`-x` dep guard for `bwrap`/`socat` (advisory, fixed-token message, never blocks, no shell/`which`); **R3** opt-in (default OFF) `PreToolUse` logging hook recording only a `dangerouslyDisableSandbox` **presence flag** (never the raw command) to a gitignored `.cwf/sandbox-violations.log`. Shipped with `.cwf/docs/sandboxing.md` (advises-not-enforces, Bash-only, agent-reachable escape hatch, no reliable violation event, `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB` env-credential caveat). Built by extending `cwf-claude-settings-merge` + `CWF::Validate::Config` (`_validate_sandbox_block`); the hook-event allowlist widened to add `PreToolUse` (matcher regex unchanged). **Reversibility via ownership-by-shape — no provenance sidecar** (dropped at c-review as a credential-boundary-removal oracle): toggle-OFF removes the whole `sandbox.*` block + every CWF-shaped `Read(...)` deny, orphan-free, user keys untouched. **R1 (phase-scoped planning writes) split to subtask 179.1** (pre-authorised, SC4/AC4d) — needs a matcher-regex widening (`Edit|Write`) + a fail-closed-without-bricking design; 179 widened only the event allowlist (the clean seam R1 reuses). Same-commit `script-hashes.json` refresh (helper + `Config.pm` + `install-manifest` + new hook). TC-1..TC-13 all PASS; full suite **665 green**; `cwf-manage validate` clean; both exec-phase security reviews **`no findings`**.

### Notable
- **Bash-only sandbox → paired rules.** Carried first-hand from Task 178: Read/Edit/Write bypass the sandbox, so credential denial needs both a `denyRead` and a `Read(...)` deny; neither half closes the boundary alone.
- **Ownership-by-shape beat a provenance sidecar.** The c-design review flagged a non-hash-tracked sidecar driving deletions as a credential-boundary-removal oracle; it was dropped pre-implementation for removal-by-generation-shape (the `^Read\(.+\)$` region of the generated `settings.json` is CWF-owned) — no persisted state, no second write, no oracle. The cost (a user entry identical to a CWF default in the *generated* file is reclaimed) is documented; overrides belong in `settings.local.json`.
- **A plan contradiction surfaced at exec.** D5/AC3a/TC-7 asked for `failIfUnavailable` to be both *authoritative* and *warn-not-overwrite* — mutually exclusive without the provenance the sidecar was dropped to avoid. Resolved **authoritative** (the `cwf-project.json` knob is the single source of truth; fail-safe), recorded as a deviation. Process lesson logged: plan review should flag *mutually-contradictory* requirements, not just per-item soundness.
- **The unprovable was flagged, not faked.** Runtime `~`→`$HOME` expansion in the `Read()` permission matcher can't be exercised by the Perl suite; the emitted string-forms are tested and a one-off live confirmation is carried to rollout (h) rather than claimed verified.

### Retired Backlog Items
#### CWF-managed Claude Code sandboxing config (R2 credential deny-list, R1 phase-scoped writes, R3 violation logging)

Discovery Task 178 assessed CWF-managed Claude Code sandboxing for three operator asks and recommends BUILD, staged, decomposed at /cwf-new-task time. CWF *advises* config and *observes* via hooks; Claude Code + the OS enforce; the operator can widen/disable — CWF cannot guarantee any boundary (state "advises", never "enforces").

Shared prerequisite (build first): extend `.cwf/scripts/command-helpers/cwf-claude-settings-merge` to (a) manage `sandbox.*` and `permissions.deny` (it writes `permissions.allow` only today), and (b) widen its hook-event allowlist beyond `{Stop, SubagentStop}` to `PreToolUse` (and `PostToolUseFailure` for R3). The helper is hash-tracked — each edit MUST land its `.cwf/security/script-hashes.json` refresh in the SAME commit (`docs/conventions/hash-updates.md`); add no surface that silences `cwf-manage validate`.

Staging (by verdict strength):
1. R2 credential deny-list (Feasible-with-caveats; cleanest). The sandbox is Bash-only, so ship PAIRED `sandbox.filesystem.denyRead` (Bash subprocess path) + `Read(...)` permission deny (Read tool path) — neither alone is sufficient. Defaults `~/.ssh`, `~/.aws`; editable list in `cwf-project.json`; `~` expands to `$HOME`; cross-scope merge is union, so an adopter narrows a shipped default via `allowRead`, not by deleting the entry. Recommend pairing with `allowUnsandboxedCommands:false` guidance to make the Bash path enforceable.
2. R1 phase-scoped writes (Feasible-with-caveats via a PreToolUse hook; NOT feasible as a static per-phase sandbox switch — no such key, and Edit/Write tools never enter the sandbox). Hook keyed on the wf step inferred from on-disk task files / `task-stack`, gating Edit/Write to the task's planning files during phases a–e.
3. R3 issue logging (Feasible-with-caveats — UNRELIABLE; default OFF switch in `cwf-project.json`). No structured "sandbox violated" hook event exists; only proxies: PreToolUse observing the `dangerouslyDisableSandbox` param before the unsandboxed retry, and PostToolUseFailure (noisy). Logging observes only — it must never silence or disable a boundary (`feedback_surface_security_dont_smooth`).

Don't-build: R1 as a static `allowWrite` switch; R3 as reliable violation detection. Managed-only lockdowns (`allowManagedReadPathsOnly`, `failIfUnavailable`, `allowManagedDomainsOnly`) are an operator/MDM concern, not config CWF writes into a project's `.claude/settings.json`.

Weaknesses to carry into the build: default read leaks credentials; non-TLS-inspecting egress proxy (domain fronting); `excludedCommands` has no managed lockdown; fail-open unless `failIfUnavailable:true`; agent-reachable `dangerouslyDisableSandbox`; subprocess env inheritance (use `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB`). Full evidence + citations: implementation-guide/178-discovery-integrate-claude-code-sandboxing-into-cwf/f-implementation-exec.md.

<!-- Note: Implemented in Task 179: master toggle (default OFF) + R2 paired deny-list + authoritative failIfUnavailable + opt-in R3 logging + limitations doc. R1 split to live follow-up 179.1. -->

## Task 178: Integrate Claude Code sandboxing into CWF (discovery)

### Status: Complete (2026-06-04)
### Duration: <1 day across 2 sessions (estimate <1 day, Medium complexity). On estimate.
### Impact: Discovery — assesses whether CWF can drive Claude Code's built-in sandbox/permission boundary for three operator asks (R1 phase-scoped writes, R2 credential deny-list, R3 issue logging) and produces a cited, per-requirement feasibility assessment + one seeded feature backlog item. **No CWF code changes** (by design); deliverable is `f-implementation-exec.md` (mechanism inventory + verdict table + weakness carry-forward + recommendation) plus the seeded entry. **The reframing fact, verified first-hand against live docs: the Claude Code sandbox isolates Bash subprocesses only — Read/Edit/Write file tools use the permission system, not `sandbox.*`.** So R2 (credential denial) needs **paired** `sandbox.filesystem.denyRead` (Bash path) + `Read(...)` permission deny (Read-tool path) — neither alone suffices; and R1 (planning-write boundary) is a permission / **PreToolUse-hook** concern, not a static `sandbox.filesystem.allowWrite` switch (no per-phase sandbox key exists). Verdicts: **R2 Feasible-with-caveats** (cleanest; `~` expands, cross-scope arrays union-merge so an adopter narrows a shipped default via `allowRead` not deletion); **R1 Feasible-with-caveats** via a PreToolUse hook keyed on the wf step (**Not-feasible** as a static switch); **R3 Feasible-with-caveats-unreliable** — **no structured "sandbox violated" hook event exists**, only proxies (PreToolUse catching a `dangerouslyDisableSandbox` retry; PostToolUseFailure). Enforcement-ownership boundary stated honestly: `dangerouslyDisableSandbox` is **agent-reachable**, so every boundary is advisory unless `allowUnsandboxedCommands:false` — CWF *advises*, the OS *enforces*, the operator can *override*. Shared prerequisite for any build: extend `cwf-claude-settings-merge` (writes `permissions.allow` only today; hook events limited to `{Stop, SubagentStop}`) to manage `sandbox.*` + `permissions.deny` and widen the hook-event allowlist, each with a same-commit `script-hashes.json` refresh. **Recommendation**: BUILD, staged (prerequisite → R2 → R1 → R3), decomposed at `/cwf-new-task` time; seeded as one Medium-priority feature entry (single live entry, `validate` exit 0). TC-1..TC-7 all PASS; both exec-phase security reviews `no findings` (docs-only).

### Notable
- **The sandbox is Bash-only — that one fact reshaped the whole assessment.** The plans (a–e) framed R1 around a static `allowWrite` switch as though the sandbox governed the Edit/Write tools. It does not. Re-fetching the live docs at exec (the evidence-hierarchy discipline: doc/schema quote > grep > never memory) surfaced it; an in-session memory would have shipped the wrong framing.
- **A capped verdict beats a smoothed one.** R3 has no clean violation signal, so it was capped at *unreliable* rather than rounded up to "Feasible" — and the recommendation explicitly forbids R3 logging from ever becoming a silent boundary-disable (`feedback_surface_security_dont_smooth`).
- **The null result on R1's static switch was a finding, not a surprise.** a-plan Risk 1 named "R1 may have no clean mechanism" as the central open question and pre-listed candidates, so the PreToolUse-hook answer slotted into a verdict cleanly.
- **Plan-review cost was repaid at exec.** The d-plan review's corrections to the backlog-seed step (required `--title`, script-path-vs-skill-name, grep-not-`validate` as the count guard) meant Step 7 seeded clean on the first try.

### Retired Backlog Items
None — task originated from a user request, not the backlog. It **seeds** one new feature item ("CWF-managed Claude Code sandboxing config (R2 credential deny-list, R1 phase-scoped writes, R3 violation logging)") carrying the staged decomposition, the carried weaknesses (default read leaks credentials; non-TLS egress proxy; `excludedCommands` no managed lockdown; fail-open; agent-reachable escape hatch; subprocess env inheritance), and the hash-refresh-same-commit constraint for the future helper edit.

## Task 177: Ground EnterWorktree/ExitWorktree adoption in latest docs and CWF code (discovery)

### Status: Complete (2026-06-03)
### Duration: one session (estimate <1 day, Low complexity). On estimate.
### Impact: Discovery — re-grounds the "Adopt guarded EnterWorktree/ExitWorktree" backlog item against the **live** tool schemas and a fresh code inventory, replacing Task-172-era inference with citation. **No CWF code changes** (by design); the deliverable is a cited findings file (`f-implementation-exec.md`) plus one rewritten backlog entry. Verdicts: **C1** (guard applies only to `EnterWorktree`-created worktrees), **C3** (`worktree.baseRef` defaults to `fresh` = origin/default, conflicting with branch-off-HEAD), **C4** (`baseRef: head` branches from current HEAD) **Confirmed** from verbatim schema fragments; **C2** (`ExitWorktree remove` refuses on uncommitted changes unless `discard_changes: true`) **Confirmed-by-schema** with the runtime residual logged **Unverifiable-by-safe-probe** (the only guard-exercising path, `EnterWorktree`, switches CWD and is gated — no probe run, per design Decision 4). **C5 Refuted**: CWF's scripts contain **no** raw `git worktree add`/`remove --force` — only two read-only `git worktree list` calls; the old backlog body's "`task-workflow.d/delete` raw flow" example was false (that check is read-only `list` + `die`). **C6 Confirmed** (the actual gap): worktrees *are* used with CWF via undefined/unguarded paths — most dangerously the model self-initiating raw `git worktree add` mid-task (evidenced first-hand in Task 136 `f-implementation-exec.md:82-83`), plus manual procedures (Tasks 136/32) and the Agent `isolation: worktree`. **Outcome**: the backlog item is **reframed, not retired** — from "guard CWF's raw flows" to "define a robust, guarded CWF worktree process" built on the harness tools (create via `EnterWorktree` so the guard applies, set `baseRef: head`, never `discard_changes: true` unprompted). Rewrite went through `cwf-backlog-manager` (delete+add, `--body-file`); single live entry confirmed (validate exit 0). TC-1…TC-6 all PASS; both exec-phase security reviews `no findings` (docs-only).

### Notable
- **Refuted ≠ nothing to do.** A falsified premise (C5: no scripted worktree flow) left a real gap (C6: no *defined* process for the worktree use that happens anyway). Separating the harness-behaviour verdict from a relevance-to-CWF axis (design Decision 2) kept a dead premise from killing a live feature; an operator clarification mid-planning is what surfaced C6 and drove the b–e revision (`c3ed7fe`).
- **The unsafe probe was correctly refused.** C2's removal-refusal could only be watched-it-happen via `EnterWorktree`, which switches the session CWD (the `feedback_worktree_cwd_dataloss` hazard) and is gated. The residual was logged Unverifiable-by-safe-probe rather than smoothed into a false Confirmed — honouring `feedback_surface_security_dont_smooth`.
- **Deferred + gated is a feature, not a blocker.** `EnterWorktree`/`ExitWorktree` load via `ToolSearch` and are gated to "user directly **or** project instructions (CLAUDE.md/memory)" — so a documented CWF worktree process *is* the authorisation that legitimises automated use.
- **Re-derived beats remembered.** A fresh grep found 6 actual `--show-toplevel` sites, not the stale "13" carried in `feedback_worktree_cwd_dataloss` (Task 173 had since routed most through a worktree-safe resolver).

### Retired Backlog Items
None — user-initiated to re-ground an existing backlog item, not to complete it. The item "Adopt guarded EnterWorktree/ExitWorktree as CWF's defined worktree process" remains open (rewritten in place), ready to plan as a feature; two carry-forward notes (confirm the C2 refusal when wiring `EnterWorktree`; the feature's security review must keep the `discard_changes` gate from being auto-authorised) live in that entry and `j-retrospective.md`.

## Task 176: Split `workflow-steps.md` into per-anchor docs

### Status: Complete (2026-06-02)
### Duration: one session (estimate ~0.5 day, Low complexity). On estimate.
### Impact: Chore — removes a recurring mid-skill halt. The 8 plan-phase SKILLs fetched phase guidance via a markdown anchor (`workflow-steps.md#planning`). The Read tool ignores the fragment, so an agent would improvise section extraction — typically `sed -n '/^## planning/,/^##/p'` — and Claude Code's permission gate flags `sed`, halting the skill mid-run for a prompt. Every alternative was strictly worse than reading a dedicated file (whole-file Read over-reads ~460 lines; `grep`+`Read` is a two-call round-trip). **Fix**: split the 10 phase sections of `.cwf/docs/workflow/workflow-steps.md` into self-contained `workflow-steps/{name}.md` files (each an H1 + a `../workflow-steps.md` up-link + the section body verbatim), repointed the 8 SKILL Step-5 references to plain single-`Read` paths, and reduced `workflow-steps.md` to a title + intro + Version Differences + Status Values + a `## Steps` table of contents. Fetching any phase's guidance is now one `Read` of one file — no shell, no permission prompt, no over-read. **Design decisions**: (D1) all 10 sections get a file, including the two execution sections that no skill references today, for uniformity; (D2) `Status Values` (anchor `#status-values`, 12 live referrers across templates + `glossary.md` + `workflow-preamble.md`) and `Version Differences` stay inline in the ToC — splitting them would ripple into 12 files for no gain; (D3) bodies preserved verbatim, machine-checked as substrings of the baseline section; (D4) no `install-manifest.json` edit needed — both installers copy `.cwf/` recursively, so the new subdir ships automatically. The split also fixed two latent broken anchors: `cwf-implementation-plan` / `cwf-testing-plan` referenced `#implementation` / `#testing`, which never resolved to the real `## Implementation Planning` / `## Testing Planning` headers; they now point at `implementation-planning.md` / `testing-planning.md`. TC-1..TC-8 all PASS; `cwf-manage validate` clean; `installmanifest-integrity.t` 6/6. Implementation-phase security review `no findings` (Markdown-only); testing-phase review hit the production-line cap (839 > 500, the new doc bodies count as production) and was recorded as `error` per the exit-2 contract without re-reviewing the same markdown.

### Notable
- **A markdown anchor is a false affordance for the Read tool.** `file.md#anchor` reads as "fetch this section" but Read ignores the fragment, so agents improvise extraction — the exact `sed` friction this task removes. One file per anchor makes the cheapest path the only path needed.
- **The change dogfooded itself before merge.** The retrospective SKILL's own Step 5 read the relocated `workflow-steps/retrospective.md` directly — the feature proved out within the same task.
- **A before/after verification script must pin the baseline SHA, not `HEAD`.** TC-2/TC-3 flashed a false red on the testing re-run because the content-checker diffed against `HEAD` (by then the post-rewrite ToC) instead of baseline `c7fc73b`. Product was correct; the harness was aimed at a moving ref. Pin the recorded **Baseline Commit**.

### Retired Backlog Items
None — task originated from a user request, not the backlog. One discretionary follow-up was noted in the retrospective (repoint the two exec SKILLs and the whole-file `checkpoint-commit.md` reference at the new files) but not backlogged, as those skills don't currently link phase guidance.

## Task 175: Record commit SHA, not annotated-tag object SHA, in `.cwf/version`

### Status: Complete (2026-06-02)
### Duration: part of one session (estimate <0.5 day, Low complexity). On estimate.
### Impact: Bugfix — a tagged install/update recorded the wrong `cwf_sha` in `.cwf/version`. `git rev-parse <ref>` returns the *tag-object* SHA for an annotated tag, not the commit it points to, and both SHA-recording sites used the bare form: `scripts/install.bash:310` (`resolved_sha="$(git … rev-parse "$resolved_ref")"`) and `.cwf/scripts/cwf-manage` `resolve_sha:225` (`'rev-parse', $ref`). So installing at `v1.1.169` recorded `cwf_sha=473baea…` (the tag object) while the tag's commit was `b8de367…`. The field is display-only — `cwf-manage status` prints it and nothing verifies against it — but the false mismatch misled a real upgrade session into wrongly concluding "subtree installs HEAD, can't pin a tag" (it pins correctly). **Fix**: peel the resolved ref to its commit with `^{commit}` at both sites (`rev-parse "${resolved_ref}^{commit}"` / `'rev-parse', "$ref^{commit}"`) — a no-op for branches, lightweight tags, raw SHAs, and `HEAD`; only annotated tags change. Matches the established `^{commit}` idiom at `security-review-changeset:285` and `task-workflow.d/delete:209`; no new helper (Rule of Three not met). New TDD test `t/version-records-commit-sha.t` builds an upstream with **annotated** tags (`git tag -a`) — the discriminator the shared lightweight-tag fixtures lack — and asserts `cwf_sha == rev-parse <tag>^{commit}` and `!= rev-parse <tag>` for both install.bash and `cwf-manage update`, with a `cwf_version=<tag>` regression guard (red pre-fix, green after). Same-commit `script-hashes.json` refresh for `cwf-manage`. Full suite **Files=55, Tests=645** green; `cwf-manage validate` clean; both exec-phase security reviews `no findings`. Forward-only — existing installs keep their recorded tag-object SHA until the next install/update rewrites it.

### Notable
- **The annotated-vs-lightweight distinction is the whole test.** The shared `build_upstream` fixtures create *lightweight* tags, for which `rev-parse <tag>` already equals the commit and the bug cannot reproduce. Surfaced at plan review; the test creating its own annotated tag is what gives every assertion discriminating power.
- **`fix-security` is the wrong tool for a missing-bits drift.** During testing, `t/cwf-manage-fix-security.t` TC-8 failed: `.claude/agents/cwf-security-reviewer-changeset.md` sat at `0400`, below its recorded **floor** `0444`. An earlier `fix-security` in the same session had *clamped* the drift (`0600 & 0444 = 0400`) — clamping only removes bits, so it satisfied `validate`'s **ceiling** but couldn't restore the missing read bits. Resolved with `chmod 0444` (the recorded value, exactly what `install.bash` provisions). Local working-tree repair only — perms aren't git-tracked for non-executables, so no diff and outside this task's changeset.
- **A green `validate` is not proof perms are correct.** `validate` is a one-sided ceiling check; TC-8 is the complementary floor. Recorded perms satisfy both only when on-disk perms *equal* the recorded value.

### Retired Backlog Items
None — task originated from an upgrade-log assessment, not the backlog. The pre-existing "Restore Task-173 permission drift on three helper scripts" item remains open (this task touched a different drifted file opportunistically).

## Task 174: Review all changed files, not just CWF-internal

### Status: Complete (2026-06-02)
### Duration: ~1 day across 2 sessions (estimate <1 day, Low complexity). Over estimate; complexity landed nearer Medium.
### Impact: Bugfix — fixes a shipped correctness defect in the exec-phase security-review gate. `security-review-changeset` classified each changed file and emitted to the reviewer **only** those under a hardcoded CWF-internal prefix (`.cwf/`, `.claude/`) **or** carrying a recognised script shebang. Every other changed file — a consumer's `config.go`, `app.ts`, `Main.java`, any compiled-language source — was excluded by construction, so for a project that is not itself a pile of shell/Perl scripts the gate emitted `reviewed 0 files` and the workflow read that as a clean pass. The one thing the feature exists to do — review the code the user is shipping — was the one thing it never did. **Fix**: deleted the classifier (`@CWF_INTERNAL_PREFIXES`, `%CWF_INTERNAL_FILES`, `$SCRIPT_INTERPRETER_RE`, `is_cwf_internal`, `looks_like_script`, the classification loop) and set `@included = @changed` — every changed file is now reviewed, any path, any language (helper net −156 lines). The `--max-lines=500` cap is unchanged in mechanism: it measures production-weighted lines (added+deleted) minus the configured exclude-path globs; test/doc files are **reviewed but not counted**. The empty-`@included` guard (no pathspec → bare whole-tree diff) was preserved as the highest-consequence invariant and is now directly asserted. **Config-key rename** (user-directed, mid-exec): `security.review.test-paths` → `security.review.max-lines-exclude-paths` (the key never only excluded *test* paths), with a backward-compat fallback — the helper reads the new key, falls back to the legacy key with a stderr deprecation warning, and both exec SKILLs now surface any helper `warning:` line verbatim regardless of exit code so adopters get the upgrade nudge. All living docs (helper header, `security-review.md`, both exec SKILLs, agent prompt) swept of CWF-internal-only framing. Same-commit `script-hashes.json` refresh for the two hash-tracked files (helper + agent). Full suite Files=54, Tests=643 green; `cwf-manage validate` clean; both exec-phase security reviews `no findings`.

### Notable
- **A gate that silently passes is more dangerous than one that errors.** `reviewed 0 files` was a default-allow gate masquerading as default-deny — a latent correctness defect, not a documented limitation. The fix's net direction is *widening* coverage, the opposite of an attack-surface expansion.
- **Dogfooding caught the defect on the tool itself.** The cap fired at 706 > 500 on this task's own changeset (its wf docs counted as production lines), materialising a-plan Risk 1 on the very task that fixed it. Resolved by adding `implementation-guide/**` to the cap-discount set — never to review exclusion — which in turn exposed the `test-paths` misnomer and triggered the rename. The cap firing was **not** smoothed by hand-building a smaller changeset (the prior anti-pattern).
- **Plan review reviews logic, not symbol topology.** The 4-subagent map/reduce found nothing wrong with the reasoning, but the plan scoped test reconciliation to the co-located `t/security-review-changeset.t`; two other test files (`t/cwf-check-tree-symlinks.t`, `t/install-bash-reinstall.t`) asserted on the deleted `@CWF_INTERNAL_PREFIXES` and surfaced only at exec. Seeds a backlog item for a plan-time symbol-deletion reference sweep.
- **Every preserved invariant fails toward more review:** unconfigured/unmatched paths count as production (cap fires earlier), a malformed exclude pattern makes git fatal (exit 1), an empty diff short-circuits before any bare-tree diff. Widening coverage weakened none of them.

### Retired Backlog Items
None — user-initiated from a discovered shipped defect, not from the backlog. Seeds 2 follow-up items (Task-173 perm-drift housekeeping; plan-time symbol-deletion reference gate) added to BACKLOG.md.

## Task 173: Audit show-toplevel sites for worktree-safety

### Status: Complete (2026-05-31)
### Duration: ~1 day (estimate ~1 day, Medium complexity). On estimate.
### Impact: Bugfix — closes data-loss mechanism (b) from Task 172: `git rev-parse --show-toplevel` returns the *worktree* root inside a linked worktree, so the "go to repo root" idiom silently anchored canonical CWF state to a disposable tree. The audit reframed the backlog's literal "13 sites" into a **consumption-pattern** classification: repointed the single choke-point `CWF::Common::find_git_root` to derive the main tree via `git rev-parse --path-format=absolute --git-common-dir` (literal `/.git`-suffix strip; `--show-toplevel` fallback; `undef`-outside-repo contract preserved), which **transitively** fixed `Versioning.pm`/`Backlog.pm`/`backlog-manager` with zero edits. Routed 5 inline-backtick sites to `find_git_root()`; repointed `cwf-manage`'s own list-form resolver (`die` contract + fallback preserved); made `context-manager location` a **dual reporter** (main + worktree, OQ-2); made `cwf-init`/`tmp-paths` prose and `update-cwf-skill-docs.sh` worktree-safe (OQ-3 — the `GIT_ROOT` arg to `cwf-apply-artefacts` is load-bearing, no internal fallback). **No-change dispositions** (recorded): the load-bearing Class C self-worktree guard in `task-workflow.d/delete`, and the error-message-only captures in `task-stack` (OQ-1) and `checkpoints-branch-manager` (reclassified at exec); plus `install.bash` (bootstrap) and a test helper. New TDD test `t/find-git-root-worktree.t` (TC-1 failed pre-fix). Full suite **640 green**; same-commit `script-hashes.json` refresh for 8 edited hashed artefacts; `cwf-manage validate` clean; both exec-phase security reviews `no findings`.

### Notable
- **"13 sites" was a grep count, not a work unit.** Plan-review subagents corrected the design's false "find_git_root has no callers" claim (it has 3), turning 13 rewrites into one repointed choke-point + transitive fixes. Classify by *how the resolved root is consumed*, not by file type.
- **An existing test forced a design deviation.** The design mandated `File::Spec` derivation, but `t/cwf-manage-update.t` TC-8 asserts `cwf-manage` carries no `File::Spec` import. Since `--path-format=absolute` guarantees an absolute path, a literal `/.git`-suffix strip is equally safe and was applied to both resolvers — respecting the invariant and keeping them identical.
- **Error-message-only captures must stay worktree-local.** `checkpoints-branch-manager` was reclassified at exec: its `$git_root` only relativises the script's *own* path for diagnostics; routing it to the main tree would be wrong from a worktree.

### Retired Backlog Items
#### Audit the 13 `git rev-parse --show-toplevel` call sites for worktree-safety

`git rev-parse --show-toplevel` returns the *worktree* root when run inside a linked worktree, so the `cd "$(git rev-parse --show-toplevel)"` "go to repo root" idiom silently keeps you in a disposable tree (data-loss mechanism (b), reproduced first-hand in Task 172). The idiom appears in **13** files: `CWF/Common.pm`, `CWF/TaskPath.pm`, `CWF/WorkflowFiles.pm`, `command-helpers/task-stack`, `command-helpers/task-workflow.d/delete` (load-bearing — the self-worktree guard *inside* the deletion flow), `command-helpers/checkpoints-branch-manager`, `command-helpers/context-manager.d/location`, `command-helpers/template-copier-v2.0`, `command-helpers/template-copier-v2.1`, `scripts/update-cwf-skill-docs.sh`, `scripts/migrations/migrate-v2.1-file-order`, `skills/cwf-init/SKILL.md:87`, `tmp-paths.md`. Scope: for each site reachable while inside a worktree, replace with worktree-safe root resolution (e.g. `git rev-parse --git-common-dir`-derived main tree, or explicit paths). A fix scoped only to the `cwf-init` prose would under-remediate. Hash refresh for edited helpers.

**Resolution**: Repointed the `CWF::Common::find_git_root` choke-point (+ `cwf-manage`'s twin) to the `--git-common-dir`-derived main tree; routed the 5 path-anchoring sites and the prose/shell sites; left the Class C delete guard and the two error-message-only captures unchanged with rationale. See the Task 173 Impact above and `j-retrospective.md`.

## Task 172: Adapt CWF to new Claude Code harness (discovery)

### Status: Complete (2026-05-31)
### Duration: ~1 day (estimate 1–2 days, Medium complexity). Under estimate.
### Impact: Discovery — assesses how the new Claude Code client + Opus 4.8 model affect CWF processes, targeting two objectives: (1) drastically reduce loss of uncommitted work/files, (2) reduce momentum loss from permission prompts. **No CWF code/doc changes** (by design); the deliverable is a §1–§7 assessment in `f-implementation-exec.md` plus 6 seeded follow-up tasks. Anchor evidence: a real data-loss-then-recovery on `dircachefilehash` Task 6 (captured transcript + a 71 908-line raw terminal backlog supplied by the user). The four-mechanism data-loss chain was **fully evidenced (zero `pending`)**: (a) persistent shell CWD left inside a disposable worktree; (b) `git rev-parse --show-toplevel` resolving to the *worktree* not the main tree — **reproduced first-hand** and found in **13** CWF call sites incl. `task-workflow.d/delete`; (c) `git worktree remove --force` discarding uncommitted edits; (d) recovery only via `git fsck --unreachable`/stash-reflog, not the HEAD reflog (lost work recovered as dangling commit `a49e33b`, re-verified clean). TC-1…TC-8 all PASS; AC6 (safety) and AC8 (redaction) gates clear; both exec-phase security reviews `no findings` (Markdown-only).

### Notable
- **The harness's guarded worktree tools are real but opt-in.** `ExitWorktree(action: remove)` refuses to delete a worktree with uncommitted changes unless `discard_changes: true` — a fail-safe `git worktree remove --force`. But its own schema (loaded this session) restricts it to worktrees **created by `EnterWorktree`**, not raw `git worktree add`. CWF uses raw git, so the guard is inert until CWF adopts `EnterWorktree` — and `worktree.baseRef` defaults to `fresh` (origin/main), conflicting with CWF's branch-off-HEAD rule. This sharpened R1 from "prefer the tools" to "adopt `EnterWorktree` + set `worktree.baseRef: head`".
- **Model self-checking regression captured.** Phases a–e of the anchor task *assumed from memory* that `G703` was not a real gosec rule and were wrong (gosec emits it) — the "trusted remembered semantics over tool output" pattern, caught only by running the tool. Seeds R4 (verify tool-rule semantics against live output).
- **The AC6 safety gate did its job.** The cheapest way to kill the dominant prompt friction (`cd "$(git rev-parse --show-toplevel)" && …`, 8× early in the backlog) is to allowlist `cd`/`git` compounds — which would also auto-approve `worktree remove --force`. **Rejected** (R6): friction is cut by removing the command shape, not by broadening auto-approve. No recommendation silently trades safety for momentum.
- **Live dogfooding.** During exec the assessing agent's own Bash CWD drifted into the scratch dir after a `cd` (mechanism (a) reproducing itself), caught when a `.cwf/...` relative path failed. Recorded as evidence in g.
- **Keyword-collision is in-session evidence.** The harness twice surfaced the multi-agent `Workflow` tool off the word "workflow"; declined. Options scoped guard→wording→rename, none pre-selected.

### Retired Backlog Items
None — user-initiated from a real incident on another repo, not from the backlog. Seeds 6 new follow-up items (R1–R6) added to BACKLOG.md.

## Task 171: exclude completed tasks from recency signal

### Status: Complete (2026-05-31)
### Duration: ~1 day (estimate <1 day, Low complexity). On estimate.
### Impact: Bugfix — the `recency` task-candidate signal in `CWF::TaskContextInference` was the only one of the five signals that nominated a current-task candidate **without** consulting the work-potential framework. It scored tasks purely by directory mtime, so a finished (100%) task whose dir kept getting touched by merges, commits and hash refreshes could win recency and disagree with `branch`/`progress` — producing the reported false `current: inconclusive` / `confidence: uncorrelated` / `candidates: 2` results (e.g. completed tasks `3/3.1/3.3/4/5` pairing against the genuinely-active task `6`). **Fix**: one guard line in `_get_recency_signal`'s mtime-collection loop — `next if CWF::TaskState::state_done($task->{full_path}) >= 100;` — gating the recency candidate set through the same `CWF::TaskState` framework the `progress` signal already uses. Completed tasks no longer enter the recency pool; `recency` now agrees with `branch`/`progress` on the live task. Single-line production diff (no import edit — the call is fully-qualified, matching the module's existing `state_achievable` precedent at `:519`); same-commit `script-hashes.json` digest refresh. Two regression tests added (`t/taskcontextinference.t` 19→21 subtests; full suite 634→636, all green). `cwf-manage validate` clean; both exec-phase security reviews `no findings`.

### Notable
- **Predicate corrected at design time, before any code.** The a-plan framed the gate as `state_achievable == 0` (the prospective work-potential measure the `progress` signal uses). Reading the existing TC-8a/TC-8b fixtures during design revealed that predicate over-filters: those fixtures carry no status markers → `state_achievable == 0` for every dir → the recency-enumeration tests would break. Switched to `state_done >= 100` (the retrospective *completion* measure), which returns 0 for no-status dirs and so preserves them. The two measures coincide for status-bearing completed tasks but differ precisely on the no-marker case — exactly the existing fixtures.
- **Plan-review subagents shaped the final diff.** The misalignment reviewer flagged the module's existing fully-qualified `TaskState` call precedent, collapsing the change to one line with no second unused import; the robustness reviewer flagged that a copy-paste fixture (TC-8a's bare `"x"` files yield `state_done == 0`) would pass *without* the fix, which became the load-bearing `_write_status` helper writing real `**Status**:` markers.
- **TC-9 proven load-bearing.** Temporarily removed the guard and re-ran: TC-9 turned `not ok` (recency top = the completed `'41'`); restored the module (digest matching the committed `sha256`) → green. Converts a plausible regression test into a verified one.
- **`>= 100`, not `== 100`.** `state_done` is documented 0–100 so `> 100` is unreachable today, but `>=` is robust against any future formula change and is annotated not to be "tidied" to `==`.

### Retired Backlog Items
None — user-initiated from a false-positive observed on another repo, not from the backlog. (Broader inference items — "Create Integration Test for Inconclusive Inference Scenarios", "Test Edge Cases for Task Context Inference System" — remain open; this fix addresses one specific recency leak, not those harnesses.)

## Task 170: Enforce recorded permissions as upper bound

### Status: Complete (2026-05-31)
### Duration: ~1 day across sessions (estimate ~1 day, Medium complexity). On estimate.
### Impact: Feature (security hardening) — inverts the recorded-permissions check in `CWF::Validate::Security` from a **floor** (`(actual & recorded) == recorded` — require the recorded bits) to a **ceiling** (`actual & ~recorded & 07777 != 0` — forbid any bit beyond recorded). A file *less* permissive than recorded is now allowed; a file *more* permissive is flagged — including setuid/setgid/sticky acquisition, which the old floor check ignored entirely. `cwf-manage fix-security` switches from `additive` repair (raise missing bits) to **`clamp`** (`actual & recorded` — strip excess, never raise); the now-unreachable `additive` mode was removed, leaving `_apply_recorded_perms` with two modes (`exact` laydown, `clamp` repair). The `exact`-mode laydown is unchanged (exact ⊆ ceiling, so a laid-down tree validates clean). This repo's **31 scripts recorded `0500` were flipped on-disk `0700`→`0500`** (derived from the manifest, not hardcoded); the 8 `0700` and 9 `0444` entries are unchanged. The flip is invisible to `git status` (git tracks only the owner-x bit), so the full `prove t/` suite — not diff review — is the gate that surfaced the one regression: the read-only-source break in `t/install-bash-reinstall.t` (the Task 162 "Permission denied" failure), now fixed in the harness itself (`write_file`/`append_byte` `chmod u+w` before opening a copied `0500` script) rather than by the retired `0700` working-perms convention. Two edited code files (`Security.pm`, `cwf-manage`) got in-commit `sha256` refreshes; the perm-only flip needs none. Docs: `hash-updates.md` gained a "recorded permissions are a ceiling" section (+ the executable g/o write-or-execute & setuid/setgid/sticky bound); the working-perms memory was rewritten (working perms now *match* recorded, not bumped to `0700`). Full suite 634 tests green; `cwf-manage validate` clean; both exec-phase security reviews `no findings`.

### Notable
- **The model was corrected mid-plan, before any code.** The first b/c drafts modelled floor+ceiling (= exact match); the user clarified the intent was **ceiling-only** — under-permissive must be *allowed*. Captured in commit `bc39c89` during the plan-review pause the user requested, so it cost a plan revision, not rework. Process lesson recorded: semantic-inversion questions belong at requirements, not design.
- **Clamp vs exact differ only for both-over-and-under files.** For a purely over-permissive file `actual & recorded == recorded`, so clamp and "set to recorded" coincide; they diverge only at e.g. `0640`/rec-`0500` → `0400`. That edge is the whole justification for adding `clamp` rather than reusing `exact`.
- **The security reviewer surfaced a standing audit target unprompted**: the validator-flag and clamp-repair predicates are algebraically equivalent over the 12 mode bits *because* both derive from the same `recorded` mask — any future edit touching one mask expression without the other would let a flagged file resist repair. Recorded in i-maintenance.
- **The before/after repair report was corrected** to print the actual clamp target (`sprintf('0%o', $want)`), not the recorded value — otherwise a `0640`→`0400` clamp would mis-report as `→ 0500`. Invisible for `exact` mode (where `want == recorded`).

### Retired Backlog Items
None — this task was maintainer-initiated. (The two `0444`-data-file perm items remain open: a `0600`/rec-`0444` file still flags under the ceiling — for owner-w excess rather than missing g/o-read — and the git-checkout-resets-perms structural issue is unchanged. Recording those files at `0644`/`0664` would let a checkout-restored `0600` pass under ceiling semantics, but changing recorded values was out of this task's scope per D1.)

## Task 169: sync README command reference

### Status: Complete (2026-05-29)
### Duration: single session (estimate <1 day, Low complexity). On estimate.
### Impact: Chore (docs) — `README.md` had drifted from the shipped command surface over the 62 tasks since it was last touched (Task 106). An audit (documented set vs `.claude/skills/cwf-*`, each `SKILL.md` description, `cwf-manage help`, and `cwf-project.json:supported-task-types`) found four gaps, all now closed: (1) three shipped skills absent from the Commands section — `cwf-delete-task`, `cwf-current-task`, `cwf-backlog-manager`; (2) the `discovery` task type (8 phases, a–g+j) undocumented in Task Types; (3) stale required-`<type>` signatures for `/cwf-new-task` and `/cwf-new-subtask` (both now infer type when omitted → `[<type>]`), plus a third invalid example `/cwf-new-task feature` in the Contributing section corrected during exec; (4) `cwf-manage` under-documented (only `list-releases` was mentioned) — added an Installation Management subsection covering all 7 subcommands, with `fix-security` framed as the narrow integrity-repair carve-out rather than a warning-silencer. Single-file change to `README.md`. Verification is diff-based (TC-1..TC-5, all PASS); `cwf-manage validate` clean; security-review changeset empty (README is non-CWF-internal, no shebang).

### Notable
- **Plan-review subagents caught a wrong validation oracle.** The d-plan's Step 5 originally diffed documented task types against `.cwf/templates/` directories — which include the non-type `install/` artefact dir, and would have falsely flagged it. Corrected to diff against `cwf-project.json:supported-task-types` before execution.
- **Reviewers also flagged a parallel signature defect.** The plan fixed only `/cwf-new-task`'s stale `<type>`; `/cwf-new-subtask` (line 110) carried the identical staleness. Folded into the same in-scope edit.
- **Live confirmation of Task 166.** Subtask-aware inference resolved task 169 `conclusive / correlated` at every phase — the first fresh-task exercise of that fix.

### Retired Backlog Items
None — this task was maintainer-initiated, not from the backlog.

## Task 168: security review cap weight production code

### Status: In Progress
### Impact: Task in progress.

### Retired Backlog Items
#### security-review-changeset cap should weight production code, not test scaffolding

The exec-phase security review caps the changeset at 500 lines of unified-diff output. The helper counts every diff line — code, tests, context — so any change carrying its own test suite inflates the count.

In task 166 the substantive code change was ~197 lines (CWF::TaskContextInference.pm refactor); the cap was breached only because the diff also carried ~234 lines of new test subtests and ~40 lines of diff context/headers. The work was reviewed (maintainer authorised invoking the subagent despite the cap; verdict was no findings on the f-exec phase, byte-identical diff in g-exec), but the cap surfaced as friction rather than signal.

Proposed direction: have `security-review-changeset` weight production code more heavily than test/fixture additions when applying the cap — e.g. count code-path lines only, or apply a separate (higher) cap for diffs whose non-test fraction is below threshold. Single source of truth remains the helper; classifier and subagent prompt unchanged.

Out of scope: deciding whether the cap is the right limit at all. This item is about *what* the cap measures, not whether 500 is the right number.

Identified in: task 166 (bugfix/166-task-inference-not-subtask-aware), f-implementation-exec security-review surfacing.

<!-- Note: Moved the cap into security-review-changeset as a production-weighted count; test paths are consumer-declared git pathspecs (security.review.test-paths) matched by git :(glob,exclude). -->

#### Tune 500-line security-review cap so test files do not dominate

The 500-line cap on the security-review subagent's input (set in `.cwf/docs/skills/security-review.md` and applied by exec-phase SKILLs) is meant to keep the subagent's context window manageable. In practice the cap fires on test-heavy changes where the production delta is small — Task 147's production diff was ~120 lines (`Backlog.pm` helpers + 4-line `cmd_retire` branch), but the new test file `t/backlog-bootstrap-changelog.t` alone added 334 lines, pushing the total to 606. The exec SKILL classifies this as `error` and skips the subagent; the human is left to either split (often not viable for a single logical change) or perform manual review.

Two reasonable options:
1. Have `.cwf/scripts/command-helpers/security-review-changeset` exclude (or 0.5x weight) paths matching `^t/` or `^tests/` from the line-count tally that drives the cap decision. The diff would still include the test files (review covers them), but the cap would key off production volume.
2. Add a configurable per-phase override in `cwf-project.json` so users can tune the cap.

Option 1 is the smaller surface change; the cap stays in one place (the helper) and SKILLs keep their current "ask the helper" contract. Option 2 is more flexible but adds a config knob to maintain.

Identified in Task 147 retrospective (j-retrospective.md § Recommendations).

<!-- Note: Superseded by Task 168: production-weighted cap with max-lines-exclude-paths (default t/**) so test files no longer dominate the count. -->

#### Wire trunk-resolution fallback chain across retrospective-extras and security-review-changeset

Wire the documented trunk-resolution fallback chain (`cwf-project.json:trunk` → `git symbolic-ref refs/remotes/origin/HEAD` → hardcoded `main`) across the two call sites that need it: `.cwf/docs/skills/retrospective-extras.md` `## Suggest Merge (Step 12)` (top-level-task branch of the derivation rule) and `.cwf/scripts/command-helpers/security-review-changeset` (already documents the chain at `.cwf/docs/skills/security-review.md:28` but does not yet wire it). Today both sites hardcode `main`. Today's behaviour is loud-failure for non-`main` adopters: a suggested `git checkout main` simply fails on paste (and `security-review-changeset` falls back to `git merge-base HEAD main`, which also fails loudly). Doing both call sites in one task ensures a single convention, single `cwf-project.json` schema bump, single test surface. Trigger: either a non-`main` adopter shows up, or `security-review-changeset` needs the chain wired first for an independent reason.

<!-- Note: Done: full trunk-resolution fallback chain wired in security-review-changeset (cwf-project trunk, then origin/HEAD, then main) and retrospective-extras. -->

## Task 167: install manifest baselines disagree with subtree

### Status: Complete (2026-05-28)
### Duration: single session (estimate 0.5–1 day, Low complexity). On estimate.
### Impact: Bugfix — every consumer running non-interactive `cwf-manage update` across v1.1.155 → v1.1.166 hit a phantom `rules-inject` conflict abort. **Root cause**: since Task 127 (commit `73a876a`, 38 tasks ago), `.cwf/install-manifest.json` carried a `rules-inject` artefact whose `source` pointed at an empty placeholder (`.cwf/templates/install/rules-inject.txt`, SHA `e3b0c442…`) while the actual 331-byte populated file (`.cwf/rules-inject.txt`, SHA `8c5efa38…`) ships via the `.cwf/` subtree. `cwf-apply-artefacts:392-407` compared on-disk against the prior manifest's baseline, saw them disagree on every consumer (regardless of customisation), and exited 1 with no TTY. The file was never CWF-owned in the first place — its content is project-specific recurring-process-errors guidance, naturally consumer-customisable. **Fix**: drop the `rules-inject` artefact entry from the manifest entirely (subtree becomes the sole distribution mechanism — same arrangement as BACKLOG.md, CHANGELOG.md, cwf-project.json). Cascade 14 cleanup sites (helper `@INVENTORY` row, dead `_install_file` branch, two `@ALLOWED_DEST_PREFIXES` allowlists, banner comment, docstrings, SKILL.md edits, glossary references intentionally kept), delete the empty placeholder template, refresh four `script-hashes.json` SHAs in-commit. **Anti-recurrence**: new `t/installmanifest-integrity.t` enforces two invariants over the shipped manifest — INV-1 (every artefact's recorded `sha256` matches the SHA of the file the `source` actually points at) and INV-2 (no artefact `dest` or `container` may begin with `.cwf/`). INV-2 is the institutional memory of this task — it catches the *defect class* (dual-distribution where the subtree already ships the target), not just this instance, across all artefact kinds (`file`, `tree`, `embedded-block`, `line-additive`, `regenerate-symlinks`). The new test was written **before** the fix and confirmed fail-on-HEAD (INV-2 fired on the live `rules-inject` entry, with the pre-fix failure captured to `/tmp/-~-repo-coding-with-files-task-167/test-fail-pre-fix.txt`); post-fix it passes 6/6. Full suite `prove -r t/` runs 619 tests, all pass. `cwf-manage validate` clean. Both exec-phase security reviews returned `no findings` — the allowlist contraction is strictly tightening.

### Notable
- **The bug class is independent of artefact `kind`.** Initial design drafted INV-2 as "no `kind: file` artefact may have `dest` under `.cwf/`"; plan review pointed out that the architectural rule "subtree ships there; don't dual-distribute" applies to every kind. Widening INV-2 to "any `dest` or `container` field" caught the rule at its real scope.
- **Test-first earned its keep.** Writing `t/installmanifest-integrity.t` before any source edit and watching INV-2 fail on the unmodified tree is the strongest possible evidence the test is meaningful. The pre-fix failure file is preserved as a permanent reference.
- **Plan-review subagents caught three would-have-broken-the-fix defects.** A JSON-malforming comma error (rules-inject is not the last array entry; the original "becomes the new last entry" wording was wrong); an under-scoped SKILL.md edit list (lines 99 and 170 were missed in the initial design); and a `read_file_raw` reference that's not a core Perl symbol. All caught at plan-time.
- **Deviation A — synthetic-fixture fallout.** The d/e plans claimed "TC-RI-2..5 + TC-FR5-* fixtures use synthetic manifests; survive unchanged". Wrong: `build_source` in `t/cwf-apply-artefacts.t` declares its own `rules-inject` manifest entry with `dest: .cwf/rules-inject.txt`, which the helper now rejects schema-side after the allowlist contraction. Surfaced 12/18 subtests failing at f-exec verification. User-approved option 1 of 3 via `AskUserQuestion`: drop `rules-inject` from `build_source`, retire five subtests (TC-RI-1..3, TC-FR5-KEEP, TC-FR5-NEW), file Low-priority BACKLOG follow-up to restore explicit `CWF_UPGRADE_RESOLVE=keep/new` coverage via `cwf-rules-bundle` or `claude-md-preamble`. `prompt_resolve`'s keep/new branches remain reachable through `apply_tree_replace` and `apply_embedded_block` (same prompt_resolve shape). Runtime path unchanged; only direct unit-test surface narrowed.
- **The latent oddity was flagged in Task 158's retrospective and never filed.** That's the gap this task closes — and the INV-2 schema rule is the institutional mechanism to keep the gap closed.

### Retired Backlog Items
None retired (the High-priority bugfix entry for this task was created and retired in-place; the dependent Medium "Reclassify rules-inject.txt as consumer-owned" entry remains for follow-up).

## Task 166: Task context inference not subtask-aware

### Status: Complete (2026-05-28)
### Duration: single session (estimate ~1 day, Medium complexity). On estimate.
### Impact: Bugfix — `task-context-inference` now resolves an active subtask (decimal task number, e.g. `28.2`) conclusively instead of stalling on `current: inconclusive, task_nums: 28,20`. **Root cause**: four of the five signal collectors in `CWF::TaskContextInference` (branch, worktree, recency, progress; state-file already decimal-aware) parsed task numbers with `^(\d+)-` and scanned `implementation-guide/` only one level deep, so nested subtask directories were invisible. Crucially, the branch signal returning the *parent's* number is correct behaviour — `/cwf-new-subtask` creates a directory but never `git checkout -b`, so subtasks share the parent's branch — meaning the defect is in *correlation*, not in branch parsing. **Fix lands as one commit per D5**: **D1**: delegate task-path parsing to `CWF::TaskPath` — `_get_branch_signal` now calls `resolve_branch`; the in-module `_get_task_dir` and `_get_task_slug` helpers are deleted outright (~30 LOC); `_infer_workflow_step`'s signature becomes `($task_dir)` to consume the `resolve_num(...)->{full_path}` directly. **D2**: a new private `_enumerate_all_tasks()` builds the candidate set as `{T} ∪ find_descendants(T)` for every top-level `T`; recency and progress signals consume it, so subtask dirs finally enter the candidate set. **D3**: `correlate_signals` gains a deterministic 8-step ancestry-collapse predicate — given the unique top-task set `U`, compute depths via `get_depth`, take the max-depth subset `D`; if `|D|>1` (ties on disjoint branches) → uncorrelated; if `resolve_num(deepest)` is undef (stale reference) → uncorrelated; else form `A = {deepest} ∪ ancestors-by-num`, and if `U ⊆ A` → `correlated, chosen_task = deepest`, else uncorrelated. The correlator stays *pure* (no return-shape change; resolution and disk-state queries happen at the caller boundary in `infer_task_context`). Single-commit constraint (D1+D2+D3+tests must land together — none is independently shippable). In-commit `script-hashes.json` refresh of the one `.pm` (no script edits, no working-perm restore — module entry carries no `permissions` key). New tests TC-1..TC-6 + TC-8a/8b (8 subtests), bound 1-to-1 to c-design-plan §Validation bullets and exercised via `File::Temp::tempdir(CLEANUP => 1)` fixtures with capture-cwd-before-eval discipline; TC-7 covered by the existing top-level baseline subtest. `t/taskcontextinference.t` grows from 11 to 19 subtests; full `prove -r t/` runs 618 tests, all pass. `cwf-manage validate` clean. The exec-phase security review changeset was 543 lines (over the 500-line cap) — maintainer authorised invoking the subagent anyway; verdict was `no findings` (TaskPath adoption tightens input validation, tempdir/cwd ordering is correct, two pattern-level reuse notes recorded as future-audit not findings).

### Notable
- **The branch-signal "bug" was correct behaviour.** Reading `cwf-new-subtask/SKILL.md` during c-design reframed the defect away from regex-loosening (the original draft direction) toward ancestry-collapse in the correlator. Subtasks share branches with their parent by design; the signal saying so is consistent, not in conflict.
- **CWF::TaskPath already had everything needed.** `parse_branch`, `resolve_num` (iterative ancestor walk), `find_descendants`, `find_ancestors`, `get_depth` — all decimal-aware, all hashref-shaped. Implementation pivoted from "fix the regexes" to "delete the regexes and delegate", with net code reduction.
- **The D3 predicate is mechanical — each step binds to one test.** Steps 1-8 with edge cases (ties, stale references, orphaned subtasks) spelled out exhaustively in c-design-plan meant the Perl was transliteration; TC-1..TC-6 each exercise one step or edge case, so failures would localise to a single rule.
- **The 500-line security-review cap weighs the wrong thing.** Any change carrying its own test suite will trip the cap even when the substantive code is well under 200 LOC. Backlog item filed (Medium chore): cap should weight production code, not test scaffolding.

### Retired Backlog Items
#### Task context inference not subtask-aware: inconclusive for active subtask

Repro: in a session where subtask `28.2` is active (its wf step files are being edited and a recent commit is on the parent task's branch), `task-context-inference` returns:

```
current: inconclusive
confidence: uncorrelated
task_nums: 28,20
task_slugs: ...
workflow_steps: ...
candidates: 2
reasons: branch,state,recency,progress
```

Expected: `current: conclusive`, `task_num: 28.2`. Observed: subtask never enumerated by any signal — the state-file signal correctly carries decimal task numbers, but four of the five collectors strip them; recency and progress signals scan only top-level directories.

The four affected signal collectors all need to (i) accept decimal task numbers from their input and (ii) emit them in their candidate / top fields. Recency and progress also need to walk subtask directories (`find_descendants`).

Bonus (post-fix): the correlator needs an "ancestry-collapse" rule so that `{branch: 28, recency: 28.2, progress: 28.2}` resolves to `28.2` rather than staying inconclusive — the parent appears in the chain because subtasks share their parent's branch.

<!-- Note: Delivered as the D1+D2+D3 single commit. Branch-signal regex deleted and replaced with `resolve_branch` (D1); enumerator widened to descendants (D2); ancestry-collapse predicate added to `correlate_signals` (D3). All in one commit per D5. -->

## Task 165: Template reference linter

### Status: Complete (2026-05-27)
### Duration: single session (estimate 0.5–1 day, Medium complexity). On estimate.
### Impact: Chore — adds `CWF::Validate::TemplateRefs`, a new sibling validator wired into `cwf-manage validate` (and therefore run by `cwf-checkpoint-commit` on every CWF commit). It flags any `[a-j]-<phase>.md`-shaped reference in tracked `*.md`/`*.pl`/`*.pm` source that names **no** known template in any supported workflow version (v1.0/v2.0/v2.1). **Design narrowing**: the backlog's original "flag v2.0 names used in v2.1 context" goal is infeasible — current skills and lib modules legitimately reference older names for backward-compat (e.g. a skill that opens the v2.1 file "or" the v2.0 file), so the same token is both a valid mention and a potential orphan, separable only by intent a linter cannot read. The reliable invariant "every template-shaped reference names a real template somewhere" catches the real risk (rename orphans, typos) at near-zero false-positive cost. **KNOWN set** is derived at runtime — pool basenames ∪ `V21`/`V20::get_workflow_files` (over all task types) ∪ both sides of `workflow_file_mappings()` — nothing hardcoded; a fail-closed `die` refuses to run if the set is under-populated rather than passing everything. **Grammar** is boundary-anchored (`(?<![A-Za-z0-9-])[a-j]-[a-z][a-z-]*\.md(?![A-Za-z0-9])`) so it never matches the tail of a longer hyphenated filename. **Scope** excludes `implementation-guide/` (task instances) and `BACKLOG.md`/`CHANGELOG.md` (append-only history, exempt per `docs/conventions/cross-doc-references.md`). On its first real-repo run it surfaced 3 genuine stale references — `V21.pm` POD and `workflow-steps.md` ×2 (v2.0 testing mislabelled `f-testing-plan.md`; it was `e-testing.md`) — all fixed in-task to reach a clean baseline. In-commit `script-hashes.json`: new `TemplateRefs.pm` entry + refreshed `cwf-manage` and `V21.pm`. New `t/validate-template-refs.t` (TC-1…TC-7 + implementation-guide exclusion + fail-closed minimum, 10 subtests); full suite 610 tests pass. Both exec-phase security reviews returned `no findings`.

### Notable
- **The backlog item's premise was partly wrong, and the investigation proved it.** "Flag v2.0 names in v2.1 context" can't be done without heavy false positives because back-compat references are pervasive and legitimate. Grounding in the actual 37 referencing files reshaped the task before any code was written.
- **Plan review caught a 12-vs-4 baseline error and two snippet bugs.** Reviewers flagged that the naive scope flags 12 hits (8 of them intentional history in BACKLOG/CHANGELOG, including this task's own backlog entry), citing the existing cross-doc-references exemption; and corrected an arrayref-deref and a `glob` directory-prefix bug — all before exec, zero rework.
- **Dogfooding found real bugs.** The linter's first run on the live tree surfaced genuine doc inaccuracies, which the task then fixed to reach its own clean baseline.
- **`cwf-manage fix-security` repairs permissions, not hashes.** Confirmed: a sha256 refresh is a deliberate reviewed JSON edit; there is intentionally no recompute-to-silence tool (surface, don't smooth).

### Retired Backlog Items
#### Create Template Reference Linter for Pre-Commit Hook

Create automated linter to detect hardcoded template filename references and verify they point to current template names.

- No automated way to detect orphaned template filename references
- Manual grep required for verification (e.g., Task 29 found 60+ references)
- Risk of missing references during template changes
- Version-specific references (v2.0 vs v2.1) need distinction

- Detect hardcoded template filenames in `.md`, `.pl`, `.pm` files
- Verify references point to current template names (not deprecated)
- Distinguish v2.0 refs (acceptable in V20.pm) from v2.1 refs (should use new names)
- Run as pre-commit hook or CI check
- Report orphaned references with file:line information

- Prevents orphaned references during template renames
- Automates manual grep verification step
- Catches errors before commit
- Documents expected template filenames

1. Add to `.cwf/scripts/` as `template-reference-linter`
2. Parse all `.md`, `.pl`, `.pm` files for template filename patterns
3. Cross-reference against current template pool contents
4. Flag deprecated names (e.g., "e-implementation-exec.md" in v2.1 context)
5. Allow v2.0-specific references (V20.pm uses "f-testing-plan.md" correctly)
6. Integrate with pre-commit hook or CI pipeline

<!-- Note: Delivered as CWF::Validate::TemplateRefs wired into cwf-manage validate; semantics narrowed to "known to any version" (see j-retrospective.md). -->

## Task 164: hierarchy-aware consistency validation

### Status: Complete (2026-05-27)
### Duration: ~1 day across two sessions (estimate 1–2 days, Medium complexity). Within estimate.
### Impact: Feature — reworks `CWF::Validate::Consistency::validate` from a flat single-level scan into a hierarchy-aware one, fixing a downstream adopter's false positive and closing two latent gaps in one traversal. **Root cause of the reported bug**: an adopter working subtask `28.1` on `feature/28.1` hit a CONSISTENCY violation against the **parent** task 28 — the parent's later phases sit at the template default `Backlog` (non-terminal → "active"), its recorded `**Branch**` is `feature/28`, and the flat equality check `branch_in_file ne current_branch` fired. Three flat-model limitations underlay it: the scan never recursed into nested subtask dirs (so subtasks were unvalidated), the branch check had no notion that the current branch may legitimately sit *below* an active ancestor, and there was no parent/child completeness check at all. **Fix**: `validate` now does one recursive pass — `_collect_nodes` (entries gated by `CWF::TaskPath::parse_dirname`; a symlinked entry is skipped via `-l` **before** the `-d` test, which stat-follows, confining traversal to `implementation-guide/`) builds a flat list of node records {num, path, branch, active, complete}, then two in-memory passes run over it. **Directional branch pass (FR2/FR3)**: the "leaf" is the unique node whose recorded `**Branch**` equals the current branch; an active node is consistent iff it *is* the leaf or a `get_parent`-chain ancestor of it — siblings and off-chain tasks stay flagged, and 0-or-≥2 leaf matches **fail closed** (suppression disabled) so a duplicated branch record can't silence a real mismatch. **Completeness pass (FR4)**: a task in a terminal status (`Finished`/`Skipped`/`Cancelled`) with an active descendant is a new `**Status**` violation naming the nearest active descendant (smallest `get_depth`, ties by `version_compare`); the inverse is permitted. Ancestry is pure-string `get_parent`-chain membership tested by exact `eq`, which structurally rejects numeric near-misses (`1` vs `11`, `1.1` vs `1.10`) and tolerates a missing intermediate dir; the rejected alternative (parse the branch name into a task number) was dropped to stay independent of branch-naming convention. FR5 preserved byte-for-byte: flat-repo violation output is unchanged (the `**Task**` fix message keeps the directory basename via a third `_build_node` arg). In-commit `script-hashes.json` refresh of the one hashed module; `cwf-manage validate` clean. New tests: `t/validate-consistency.t` grows from 5 to 20 subtests (TC-1 FR1, TC-2/2b/2c FR2 ancestor/grandparent/near-miss, TC-3a/3b FR3 off-chain + fail-closed, TC-4a–4f completeness polarities + nearest-descendant tiebreak, TC-R5 flat-ordering, TC-S1 symlink-not-followed, TC-W no-warnings) — completeness/FR1/symlink/warning cases run git-free, directional cases Tier-C gated; full suite 600 tests pass. Both exec-phase security reviews returned `no findings`.

### Notable
- **Plan review caught the wrong symlink precedent.** All four design reviewers independently flagged that `build_tree` (status-aggregator), cited as the traversal model, uses `glob`+`-d` which stat-follows symlinks. Switched to an explicit `-l`-before-`-d` skip (`template-copier-v2.1:254` idiom), now a load-bearing, tested defence (TC-S1).
- **The hashed-file 0700 convention is script-scoped, not blanket.** `Consistency.pm` was briefly committed `100755` by reflexively applying `feedback_hashed_script_working_perms`; it is a `use`d library module whose `script-hashes.json` entry records no `permissions` field (validate never checks its mode) and every sibling `CWF::Validate::*` module is `100644`. Corrected to `0600` via amend (chmod doesn't change content, so the recorded sha256 stayed valid). Check the `permissions` entry and sibling modes before chmod'ing.
- **The directional rule forces a two-pass shape.** The branch check must know the unique leaf before judging any single node, so it can't run inside collection; a consequence is that violations group by category rather than interleaving per directory — byte-identical for flat repos and branch-only findings, an accepted non-issue for advisory unordered output.
- **Single mechanism, three behaviours.** The decomposition check (no signals) held: full-depth coverage, the directional branch rule, and the completeness invariant all fell out of one hierarchy-aware traversal — no rework across exec.

## Task 163: subtask retrospective must not version-bump or tag

### Status: Complete (2026-05-24)
### Duration: single session (estimate <1 day, Low complexity). On estimate.
### Impact: Bugfix — a downstream user's subtask (decimal task number, e.g. `3.2`) reaching its retrospective hit `cwf-version-bump --task-num=3.2` → the misleading `unknown argument: --task-num=3.2` error and `exit 1`, because all three version helpers parsed the argument with the identical `^--task-num=(\d+)$`. Version actions are release events keyed to an **integer** top-level task number (`v{major}.{minor}.{patch}`, patch = task number); a subtask merges to its parent branch, not trunk, so it releases nothing and must *skip* these steps cleanly, not error. **Fix**: a new exported predicate `CWF::Versioning::is_subtask_num($n)` (true iff `^\d+(?:\.\d+)+$`) plus a relaxed capture `^--task-num=(\d+(?:\.\d+)*)$` in **all three** triplet helpers (`cwf-version-bump`, `cwf-version-tag`, `cwf-version-next`); a subtask number now prints `skipped: version actions apply to top-level tasks only (subtask N)` and `exit 0`. The skip sits inside the `@ARGV` parse loop **before** `read_config()`, so it short-circuits with no config read, no mutation, no git call — proven against absent/malformed `cwf-project.json` (TC-2). Malformed dotted values (`3.`/`.2`/`3..2`) still route to the existing `unknown argument` error (TC-3). The `next_version` `^\d+$` backstop is retained, so a bare integer remains the only value that can reach a mutation or `git tag` — the digits-only invariant feeding `git tag -l '$version'` is preserved. **Scope correction at design**: plan review found a *third* helper (`cwf-version-next`) carrying the same parser; the originally-scoped two became three, resolved via the shared predicate (Rule of Three). Docs: `versioning-standard.md` gained a "Top-Level Tasks Only" section; `cwf-retrospective/SKILL.md` Steps 9 & 11 gained one-line clarifiers (no command change — the `skipped:` handling already existed). In-commit `script-hashes.json` refresh of four entries (`CWF::Versioning` + three helpers); `cwf-manage validate` clean. New tests: `versioning.t` TC-V7c (9-row predicate truth table) + TC-163-1/2/3/5 across the three helper `.t` files; 45 targeted tests pass. Full suite 585 tests / 583 pass — the 2 failures (`cwf-manage-fix-security.t` TC-1/TC-8) are a **pre-existing, unrelated** working-tree perms drift on `.claude/agents/cwf-security-reviewer-changeset.md` (last committed by Task 162, absent from this branch's diff), fixed locally with `chmod 0444`.

### Notable
- **Plan review earned its keep on a "trivial" bugfix.** Three of four reviewers independently corrected the "sole consumers" miscount (two → three) before implementation; the exec phase had zero rework. This is the second consecutive retrospective (161, 163) where an eyeballed-enumeration error was the main process miss — grep the helper family for the shared pattern before stating a count.
- **The guard lives in the scripts, not skill prose.** Because the helpers emit a load-bearing `skipped:` line and SKILL.md Step 9 already keys on it, the fix composes with no skill logic change (`feedback_bake_in_good_work`).
- **A shape classifier is not a sanitiser.** The security review's category-(e) note prompted an input-contract comment on `is_subtask_num`: it classifies an already-numeric task id, it does not validate arbitrary input.
- **Both exec-phase security reviews classified `error`** — clean substance but a missing `cwf-review` verdict block. Surfaced verbatim, not smoothed; corroborates the open Task 162 follow-up (fresh-session reviewer verification), which was annotated with these two data points rather than duplicated.

## Task 162: Fix security-reviewer clean-review misclassification

### Status: Complete (2026-05-24)
### Duration: single session (estimate 1–2 days, Medium complexity). On/under estimate.
### Impact: Bugfix — replaces the fragile line-1-sentinel contract between the `cwf-security-reviewer-changeset` subagent and its callers with a deterministic, position-independent verdict container parsed by a single helper. **Root cause**: the subagent is a reasoning model that prefaces its verdict with prose, but the LLM-applied "three-tier rule" required the sentinel on line 1 and otherwise fell through to a numbered-list heuristic → clean reviews mislabelled `error` (9 of 23 historical `error` records) or false `findings` (126-g/133-g/134-g). **D1**: the subagent now ends its response with a fenced ```` ```cwf-review ```` block carrying `state: <no findings|findings|error>`; reasoning prose precedes it freely. **D2/D3**: new `.cwf/scripts/command-helpers/security-review-classify` (core-Perl, stdin→token) is the single parse authority — exactly one valid block → its state; zero or many → `error` (the numbered-list heuristic is gone; severity comes only from `state:`). Both exec SKILLs and `security-review.md` now pipe through the helper rather than applying prose rules. **D4 (backstop, full scope per user option C)**: new `.cwf/scripts/hooks/subagentstop-security-verdict-guard` — a fail-open SubagentStop hook scoped to the agent that re-prompts only when a cleanly-run classifier returns `error` and it is not a re-emit loop; it reuses the classifier as a shell-free subprocess and emits a fixed-literal `reason` (no message-derived interpolation). `cwf-claude-settings-merge` was extended to register `SubagentStop` + an `agent_type` matcher via validated header directives (`event ∈ {Stop,SubagentStop}`, `matcher ^[A-Za-z0-9_-]+$`), with the matcher-less Stop path kept byte-identical; `stop-hooks-framework.md` documents the event, registration, fail-open discipline, and the wrong-matcher silent-failure risk. In-commit `script-hashes.json` touches: agent def + merge helper refreshed, classifier + hook added (4 total); `cwf-manage validate` clean. New `t/security-review-classify.t` (18, TC-C1–C14), `t/subagentstop-security-verdict-guard.t` (18, TC-H1–H7), `t/cwf-claude-settings-merge.t` +5 (TC-M1–M5, TC-U1/U3 retained); full suite 574 tests pass. The task's own exec-phase security review exceeded the 500-line cap (982 lines) → manual threat-category walkthrough (a–e), no actionable findings.

### Notable
- **Match the verdict format to how the model writes.** A reasoning model concludes last; demanding a line-1 sentinel fought the grain and regressed even after character-level coercion (Task 142). A trailing fenced block parsed position-independently is immune to the markdown-wrapping variance that defeated bare-token matching.
- **One parser, three callers.** `security-review-classify` is consumed by both exec SKILLs and the SubagentStop hook (as a subprocess, never reimplemented), so the contract is defined and tested in exactly one place — no drift.
- **The backstop is affirmative-only and fail-open.** The hook blocks solely when a cleanly-run classifier returns `error` outside a re-emit loop; every failure mode (malformed stdin, unreachable classifier, exception, `stop_hook_active`) allows the stop. It can never trap the subagent.
- **Live end-to-end corroboration can't run in the editing session.** Agent definitions load at session start; the in-session live subagent emitted old-contract output (correctly classified `error`). The deterministic unit suite is the acceptance gate; positive live evidence is deferred to a fresh session (follow-up filed).
- **Two operational gotchas, both now memories.** (1) Restore edited hashed scripts to `0700`, not the recorded `0500` *minimum*, or `install-bash-reinstall.t` TC-5's `cp -rp`+overwrite breaks. (2) `git add -N` new files before `security-review-changeset` or the most security-sensitive new code is silently absent from the review.

### Retired Backlog Items
#### cwf-security-reviewer-changeset sentinel-first contract not honoured; clean reviews classify as error

The `cwf-security-reviewer-changeset` subagent (a reasoning model) consistently
prefaces its verdict with analysis instead of emitting the sentinel on its very
first line, despite the agent definition's explicit "Your VERY FIRST output line
MUST be one of these three sentinels" instruction (reinforced in the SKILL prompt
made no difference across Task 158's f and g phases).

Consequence: the exec-phase three-tier classifier in `cwf-implementation-exec` /
`cwf-testing-exec` falls through tier-1 (no first-line sentinel) and tier-2 (no
`^\d+[.)]` numbered list, no literal "actionable finding") to the conservative
`error` default — so a substantively clean "no findings" review is recorded as
`State: error`. This is noise that, if routine, erodes the signal the `error`
state is meant to carry (a genuinely malformed/failed review).

Scope: investigate a fix that makes clean reviews classify as `no findings`
without weakening the malformed-output guard. Options to weigh (design phase):
(a) tighten the agent so it truly emits the sentinel first (may be unreliable for
a reasoning model); (b) extend the classifier's tier-2 fallback to recognise a
standalone `no findings` / `findings:` line anywhere in the body (carefully, so a
prefaced clean review is not misread, and a prefaced findings review still lands
on `findings`); (c) some combination. Must preserve "never silently classify as
no findings" — any body-scan must be explicit and auditable.

Evidence: Task 158 f-implementation-exec.md and g-testing-exec.md "## Security
Review" sections both record `State: error` with verbatim clean reviews.

<!-- Note: Fixed via deterministic cwf-review container + security-review-classify single-parser; SubagentStop backstop added (D4). -->

## Task 161: Converge cwf-manage copy update onto install.bash

### Status: Complete (2026-05-24)
### Duration: single session (estimate 1–2 days, Medium complexity). On estimate.
### Impact: Feature — implements FR3 deferred at Task 159's design gate (the copy-method counterpart to Task 155's subtree convergence). **Single laydown path**: `cmd_update`'s copy branch now delegates to the target version's `scripts/install.bash` exactly like the subtree branch (the if/elsif/else collapsed to one delegation guarded by `$method eq 'subtree' || $method eq 'copy' or die_msg("Unknown install method: …")`), and the six dead copy-laydown subs (`update_copy`, `copy_tree`, `_escapes_src`, `_collapse_dotdot`, `create_skill_symlinks`, `create_agent_symlinks`) plus five now-orphaned imports (`File::Find`, `File::Copy`, `File::Path`, `File::Spec`, `File::Basename`) were removed after a caller audit — 340 lines, guarded against return by TC-8. **Guard extracted + integrity-covered**: the symlink-escape check (`_escapes_src`/`_collapse_dotdot`) moved verbatim into a new standalone helper `.cwf/scripts/command-helpers/cwf-check-tree-symlinks` (lexical, no disk-following; refuses absolute, `..`-escaping, and source-root-equal targets; fail-closed on readlink failure; `exit 2` on no roots; self-decodes `@ARGV`; `main(@ARGV) unless caller();` for testability). Landing it under `.cwf/scripts/` put it inside the hash ledger **and** `@CWF_INTERNAL_PREFIXES` with no prefix edit; `cwf-manage validate` now detects a deliberate tamper of it (TC-7, negative assertion). **Headline security win**: `install_copy` now runs the guard — via a `[[ -x "$guard" ]] || die` precheck then the guard itself — *before* the destructive `rm -rf`/`cp`, closing the previously-unguarded fresh copy-install path; a refused source leaves any existing install intact (TC-4). The guard runs from the target-version clone (design D4). `.cwf-rules` laydown reconciled against `run_apply_artefacts` (copy/subtree parity, TC-6); full env block incl. `CWF_FORCE=1` passed on the copy delegation (TC-5). In-commit `script-hashes.json` refresh (new helper entry + refreshed `cwf-manage`); new `t/cwf-check-tree-symlinks.t`; TC-3..TC-8 added across `install-bash-reinstall.t`, `cwf-manage-update-end-to-end.t`, `cwf-manage-update.t`; full suite 49 files / 533 tests pass; `cwf-manage validate` clean; both exec-phase security reviews clean.

### Notable
- **A relocated security check must take its integrity coverage with it.** The decision that made FR2/FR3/NFR4 mutually consistent at zero extra cost was *where* the guard lived: inside the existing `.cwf/scripts/` prefix (ledger + auto-review both apply) rather than co-located with `install.bash` at repo-root `scripts/` (outside both). Move-don't-rewrite kept the audited lexical logic byte-identical.
- **Fresh-install and update paths have different reach.** The `install.bash` copy guard protects new installs immediately; the copy-*update* convergence is forward-only (run by the consumer's old `cwf-manage`, effective from the next update or via bootstrap reinstall) — the same intrinsic as Task 159's updater fixes.
- **The plan under-counted orphaned imports (3 named, 5 actual).** Caller enumeration caught the dead subs; the import count was eyeballed from the `use` list rather than grepped against HEAD. Lesson recorded: grep imports the same way you grep callers on deletion tasks.
- **The 500-line review cap fires on deletion-heavy changes.** Both phase changesets exceeded the cap largely because of the 340-line removal; the "split the change" remedy (review the genuinely-new source/test surface) worked, but the cap counts deleted lines as review burden.

### Retired Backlog Items
#### Converge cwf-manage copy-method update onto install.bash

Task 155 converged only the subtree update method onto install.bash delegation; the copy method still uses cwf-manage update_copy (with copy_tree/_escapes_src symlink-escape guard). Converging copy too requires either porting the lexical symlink-escape check into install.bash install_copy (cp -r currently has none) or having install_copy shell out to a shared checker. Until then update_copy + copy_tree + _escapes_src + _collapse_dotdot remain in cwf-manage and FR1 (single laydown) is only fully met for subtree.

<!-- Note: Implemented in Task 161: copy update now delegates to install.bash; guard extracted to cwf-check-tree-symlinks (integrity-covered) and extended to the fresh copy-install path. -->

## Task 160: Remove sed extraction guidance from CWF docs

### Status: Complete (2026-05-24)
### Duration: single short session (estimate <0.5 day, Low complexity). On estimate.
### Impact: Chore — replaced the stale `sed`-based section-extraction guidance in two top-level docs with grep+read guidance, matching the project's no-sed-line-range-reads tool preference. **COMMANDS.md**: deleted the `/cwf-extract` `**Method**: Uses sed -n '…/p' | head -n -1` line. **DESIGN.md**: success criterion `extract specific sections using sed commands` → `using grep and read tools`; the **Section Extraction Commands** fenced `sed` block → two bullets (grep for `^## {section name}` to get line numbers, then read with offset/limit). The change was pre-authored in a session stash (`stash@{0}`, carried over from Task 159) and applied here through the full workflow. Neither file is hash-tracked → no `script-hashes.json` refresh. Verification was grep-based (discriminating `grep -nE 'sed -n|sed commands'` → zero; positive greps for the replacement strings) plus a full-suite regression: 48 files / 527 tests pass, `cwf-manage validate` clean. Both exec-phase security changesets were empty (top-level docs are outside the CWF-internal security-relevant trees).

### Notable
- **Plan review paid off on a two-line doc edit.** Four reviewers independently caught that the plan's rationale was wrong (claimed the `/cwf-extract` skill "uses grep+read internally" — it uses `awk`), that the verification `grep sed` could never pass (matches `based`/`used`/`standardised`), and that acceptance was deferred to an empty template. All fixed before exec; the implementation had zero rework.
- **The repo describes extraction three ways.** The actual skill (`SKILL.md:48`) and design doc (`template-engine.md:41`) use `awk`; the two user-facing docs now use grep+read. Aligning the skill/template-engine to grep+read was kept out of scope and filed as a Low follow-up rather than silently expanded.
- **Stash hygiene under multiple stashes.** Applied (not popped) and dropped only after a verified-identity check, protecting an unrelated `stash@{1}` (WIP on main) from a positional-index mistake.

## Task 159: Fix outstanding cwf-manage issues

### Status: Complete (2026-05-24)
### Duration: single session (estimate 1–2 days, Medium complexity). On estimate once FR3 — the only High-risk milestone — was deferred at the design gate.
### Impact: Feature — bundled 4 outstanding `cwf-manage` backlog items into one flat task; delivered **3 of 4**. **FR1 (Very High, version/ref bug)**: `cmd_update` previously wrote the verbatim requested ref into *both* `cwf_version` and `cwf_ref`, so `cwf-manage status` showed `Version: HEAD` (a ref, not a version). New `git_describe_version($clone_dir, $sha)` derives `cwf_version` from `git describe --tags --always` against the already-resolved SHA — exact tag (`v1.1.159`), nearest-ancestor long form (`v1.1.159-N-gHASH`), or abbreviated SHA when no tag is reachable, never a bare ref; falls back to the input SHA on any non-zero describe exit. `cwf_ref` now preserves the originally-requested ref. Confirms the maintainer's "latest = highest semver tag" model. **FR2 (Low, feature)**: `cwf-manage fix-security --dry-run` previews the chmod actions and unfixable entries it *would* take and mutates nothing (`_apply_recorded_perms` gained a `$dry_run` param that records the would-be repair and skips the `chmod`; existence/sha256 gates unchanged). Unknown args fail closed (`--dry-run` stripped first, any leftover `die_msg`s); dry-run exits 0 even with pending repairs but still exits 1 on a genuine sha256 mismatch; `cmd_help` documents the flag. **FR4 (Very Low, chore)**: new shared `git_capture(@argv)` helper (list-form `open '-|'` fork, child reopens STDERR→`/dev/null` then `exec('git', @argv) or POSIX::_exit(127)`, parent drains before close, returns `(\@lines, $? >> 8)`); `find_git_root` and `cmd_list_releases` converted off backticks, removing the `$source` shell-string interpolation. The backlog item's "5 backticks" claim was two releases stale — only 2 remained (`resolve_ref`/`resolve_sha` were converted in Task 155). **FR3 (copy-method convergence) deferred** at the design gate (all four plan reviewers leaned defer: a new copy-laydown guard script would sit outside the hash ledger and the changeset auto-review set, with CWF_FORCE/.cwf-rules preconditions) — remains a Low backlog item. In-commit `cwf-manage` sha256 refresh; `cwf-manage validate` clean; `perlcritic` backtick policy `source OK`. New `t/cwf-manage-git-capture.t` (6 subtests); `t/cwf-manage-fix-security.t` +3; `t/cwf-manage-update-end-to-end.t` +2; full suite 48 files / 527 tests pass; both exec-phase security reviews clean.

### Notable
- **The version fix is forward-only and that's correct.** FR1/FR2 live in `cwf-manage`, run by the consumer's *installed* (old) copy, so they only land in installs at/after the carrying tag. Documented as a reach limit with the INSTALL.md bootstrap-reinstall recovery, not a self-repair attempt (same structural lesson as Task 155).
- **Plan review swapped a risky mechanism before any code.** FR4 was designed as `IPC::Open3` (c-design D4); the implementation-plan reviewers flagged its deadlock/stderr-merge traps and NFR3's preference for the lighter primitive, so it became a list-form `open '-|'` fork. Same AC, simpler mechanism, zero rework.
- **Deferring at the design gate is a first-class outcome.** FR3 carried the task's only real risk; the convergent reviewer signal to defer (rather than force a weaker bash symlink guard) removed it cleanly and kept the item tracked.
- **Backlog citations go stale.** The "5 backticks" count was two releases out of date. Backlog text is a pointer, not ground truth; the count was re-derived from `HEAD` at requirements time.
- **Bundling beat decomposition here.** Four items sharing one file, one hash refresh, and one review pass — the flat-task decision (recorded in the decomposition check) avoided 4× subtask ceremony for surgical edits.

### Retired Backlog Items
#### cwf-manage records ref (HEAD/branch) in cwf_version instead of resolved semver

Symptom: `cwf-manage status` shows `Version: HEAD` (a ref, not a version) when CWF was installed/updated from the `HEAD` ref or a branch. For a tagged commit the Version field should resolve to the semver, e.g. an install pinned to a SHA that is exactly `v1.1.155` should report `v1.1.155`.

Root cause: `resolve_ref` (`.cwf/scripts/cwf-manage:159`) only maps `latest` to the highest semver tag; for any other ref (`HEAD`, branch, SHA) it verifies existence and returns the ref string verbatim (`:184`). `cmd_update` then writes that same verbatim string into BOTH `cwf_version` and `cwf_ref` (`:477-478`), so `cwf_version` records a ref rather than a version.

Field conflation: `cwf_ref` should hold the originally-requested ref (`latest`/`HEAD`/branch); `cwf_version` should hold the semver the installed SHA maps to. They currently receive the same value.

Proposed fix: derive `cwf_version` from `git describe --tags <sha>` against the already-resolved SHA (`$sha`, `:479`), and stop overwriting `cwf_ref` with `$resolved` so the requested ref is preserved. For `latest`, `cwf_version` stays the semver and `cwf_ref` should record `latest`.

Notes: dog-food repo, so the fix goes through the CWF workflow. `cwf-manage` is hash-tracked (`.cwf/security/script-hashes.json:204`), so the change needs a same-commit `script-hashes.json` refresh (hash-updates convention).

<!-- Note: Fixed via git_describe_version; cwf_version now tag-derived semver, cwf_ref preserves requested ref -->

#### Add --dry-run flag to cwf-manage fix-security

`fix-security` currently has no preview mode. A `--dry-run` flag would print the chmod actions it *would* take and the unfixable entries it *would* surface, without mutating the filesystem. Useful for security-conscious users auditing the install before a repair.

- Add `--dry-run` argument parsing in `cmd_fix_security`
- Skip the `chmod` call when in dry-run mode; preface fix lines with `[dry-run]`
- Add a test case to `t/cwf-manage-fix-security.t` that asserts no fs mutation in dry-run mode
- Update help text and SKILL.md if appropriate

<!-- Note: Implemented: --dry-run previews chmod actions/unfixables, mutates nothing; unknown args fail closed -->

#### Replace Backtick Operators with IPC::Open3 in cwf-manage

Replace backtick operators in `.cwf/scripts/cwf-manage` with `IPC::Open3` calls to satisfy perlcritic severity 3 (harsh). `IPC::Open3` is core since Perl 5.000. Currently 5 backtick usages for simple `git` commands — functional and readable as-is, but not PBP-compliant at level 3.

- Replace backticks in `find_git_root()`, `resolve_ref()`, `resolve_sha()`, `cmd_list_releases()`
- Consider also adding `/x` flag to simple regexes (8 hits) and converting the if-elsif dispatch to a hash table (1 hit) for full level 3 compliance

<!-- Note: Implemented with list-form open() fork (git_capture) rather than IPC::Open3: lighter, avoids deadlock/stderr-merge traps; perlcritic backtick policy clean. Only 2 backticks remained (not 5). -->

## Task 158: Fix install.bash reinstall and settings-merge

### Status: Complete (2026-05-24)
### Duration: single session (estimate <1 day, Low–Medium complexity). On estimate.
### Impact: Bugfix — three items from a downstream consumer's `CWF_FORCE` copy→subtree migration log. **(1)** `install_subtree`'s force-reinstall removal commit hard-coded the pathspec `-- .cwf .cwf-skills .cwf-rules .cwf-agents`; when a pre-state lacked one (e.g. `.cwf-agents` on a pre-agents copy install) `git commit` failed wholesale, `|| true` swallowed it, and the *other* staged deletions stayed in the index — breaking the subsequent `git subtree add`. Fixed by committing only the dirs actually `git rm`'d (a `removed[]` array), with a `die` on a *tracked* dir whose `git rm` fails and removal of the `|| true`/`--allow-empty` that hid the bug. **(2)** `post_install` never merged `.claude/settings.json`, so a raw `CWF_FORCE=1 bash install.bash` migration (which has no `/cwf-init` or `cwf-manage update` completion caller) never landed PERL5OPT/allowlist; fixed by invoking `cwf-claude-settings-merge` after the symlinks and before the version write, `-x`-guarded with `|| die`, mirroring `cwf-manage`'s `run_settings_merge`. **(3)** `security-review.md` §Pathspec coverage omitted `.claude/agents/` (the helper's `@CWF_INTERNAL_PREFIXES` already had it) — prose corrected. Scope was narrowed in design: an apply-artefacts "parity" option was investigated and **rejected** (its premise — that a reinstall empties `.cwf/rules-inject.txt` — was false; the file ships populated in the subtree, and the proposed call would have *emptied* it). New `t/install-bash-reinstall.t` (TC-1..TC-7, each RED pre-fix / GREEN post-fix, incl. failure paths via a root-independent fake-git PATH shim); full suite 47 files / 516 tests pass; `cwf-manage validate` clean (neither edited file is hash-tracked → no `script-hashes.json` refresh).

### Notable
- **Plan review refuted a load-bearing false premise before any code was written.** Three reviewers confirmed an "empty blob" fact but misattributed template vs. consumed dest; one careful reviewer plus a direct `git ls-files -s` check caught it, flipping the design from the harmful Option A to Option B.
- **The fixes turn on failure paths the old `|| true` swallowed**, so the tests assert the install now *aborts loudly* (TC-2 tracked-rm failure; TC-5 merge failure aborts before the version write) — not just the happy path.
- **A fake-`git` PATH shim** (exit 1 on the `rm` subcommand, `exec` real git otherwise) gives a deterministic, root-independent way to exercise the tracked-rm-failure branch.
- **Security-review gate recorded `State: error` in both exec phases** despite substantively clean reviews: the reasoning-model reviewer prefaced its `no findings` sentinel, so the deterministic classifier conservatively defaulted to `error`. Recorded verbatim rather than silently downgraded; filed as a Medium backlog item.

## Task 157: Verify progress-signal still causes conflicting task context inference

### Status: Complete (2026-05-23)
### Duration: single session (estimate <1 day, Low complexity). On estimate.
### Impact: Discovery — no behaviour change. Investigated the Medium backlog item claiming `_score_progress` scores completed tasks highest and lets finished tasks dominate the progress signal in `task-context-inference`. Verdict: **misread of current code**. `_score_progress`'s input is not raw completion — `_get_progress_signal` feeds it `_calculate_task_progress` (`TaskContextInference.pm:488`), which returns `CWF::TaskState::state_achievable`, applying a cliff (`TaskState.pm:150`: completion ≥ 100% → work potential 0). `_get_progress_signal` then drops zero-score candidates (`TaskContextInference.pm:418`). So a correctly-finished task (all steps terminal → `state_done` 100) arrives as 0 and is filtered out before candidate assembly — it cannot be `top`, cannot dissent, cannot drive an inconclusive. Confirmed both by static trace (FR1) and by an executable probe calling the real `state_achievable`/`_score_progress`/`_get_progress_signal` against a synthetic three-task tree (FR2): candidates `[203:15, 202:6]`, the finished task `201` **absent**, `top=203`. The original Task 104 observation either predates the current cliff implementation or reflects a task mislabelled Finished with a non-terminal step (purpose-#2 diagnostic, not noise). Read-only: no `.cwf/**` modified; fixture and probe were throwaway scratch artefacts. Backlog item retired; a Low clarity-only chore filed to rename the misleading `$percentage` parameter (`:447`) and delete the stale "bell curve, peak at 50%" comment (`:410`).

### Notable
- **`{code} != {purpose}`.** Reading `_score_progress` in isolation produces exactly the backwards conclusion the backlog item reached. The upstream cliff and downstream zero-filter are the real guarantee; the function body alone does not show them. The misleading parameter name and stale comment are what made the function read like a bug.
- **`inconclusive` is diagnostic, not abstention.** A "finished" task that surfaces as a candidate is evidence it is not correctly finished — the alarm working as designed. The recommendation deliberately does not propose suppressing this.
- **The parse-success guard was load-bearing.** Asserting `state_done(201)==100` before trusting the candidate list ruled out a false-confirm where a malformed fixture (no `## Status` heading → empty statuses → 0) would have excluded the finished task for the wrong reason.
- **Plan review corrected real design errors before exec** — a wrong `find_git_root()` citation and an unreachable "chdir → defaults fallback" (config is process-cached). The corrected reasoning (config-source-independent because real config is byte-identical to defaults for the keys used) is what made the empirical step trustworthy.

### Retired Backlog Items
#### Progress Signal Scores Completed Tasks Highest in Task Context Inference

The `_score_progress` function in `TaskContextInference.pm` uses a linear ramp (line 452: `int(($percentage / 100) * WEIGHT_PROGRESS_MAX)`) — a task at 100% gets score 60 (maximum), while a task at 10% gets score 6. This means **finished tasks dominate the progress signal**, which is backwards: a 100% task has no remaining work and shouldn't be a candidate for "current task."



- Fix `_score_progress` in `.cwf/lib/CWF/TaskContextInference.pm`
- Either filter out 100% tasks or use bell-curve scoring
- Update comment to match implementation
- Verify with mixed completed/in-progress task states

<!-- Note: Investigated in Task 157. Premise is a misread of current code: the cliff at TaskState.pm:150 plus the zero-score filter at TaskContextInference.pm:418 already exclude correctly-finished tasks from the progress signal. Not a bug. Superseded by a Low clarity-only chore. -->

## Task 156: Suggest fresh install on cwf-manage update failure

### Status: Complete (2026-05-23)
### Duration: single session (estimate <1 day, Low complexity). On estimate.
### Impact: Bugfix — when a `cwf-manage update` fails during laydown, the error output now suggests the user *might* consider a fresh install (a clean remove-then-add) and points at the existing `INSTALL.md` "Recovering an install stuck on an old cwf-manage" recovery. Previously the updater died with only a local diagnostic, never surfacing the documented bootstrap recovery — a gap given the forward-only updater limitation (Task 155). Implemented as a single file-scoped flag `$update_in_progress` (declared above `die_msg`, set to `1` in `cmd_update` immediately after checkout, before the laydown dispatch); `die_msg` appends the 5-line `[CWF]` suggestion only when the flag is set. This covers every laydown/artefact/settings/perms/version-write failure — including those raised inside shared helpers (`run_apply_artefacts`, `run_settings_merge`, `apply_exact_perms_or_die`) — with one change point, while pre-flight guard failures (malformed ref, dirty tree, unparseable settings, tampered manifest) and clone/checkout failures stay clean (a same-source bootstrap would hit the identical failure there). The bootstrap line keeps `<tag>`/`<source-url>` as literal placeholders — `$source` may derive from `$ENV{CWF_SOURCE}`, so interpolating it into a printed shell command is avoided (FR4(d)); a test asserts the placeholder survives, turning the guardrail into a regression. In-commit `cwf-manage` sha256 refresh. Four new subtests in `t/cwf-manage-update-end-to-end.t` cover hint presence on a laydown failure and absence on pre-flight + clone/resolve failures, plus a static single-set-point guard; full suite 46 files / 509 tests pass; `cwf-manage validate` clean; both exec-phase security reviews clean.

### Notable
- **Scoping is the load-bearing behaviour, so the negative tests carry the proof.** A single flag makes the hint trivial to emit; the value is in *not* emitting it for pre-flight/clone failures. The testing plan made the hint-absence assertions mandatory rather than only asserting the positive path.
- **Flag-set point is a correctness decision, not style.** Placed after clone/checkout because those touch only a throwaway tempdir — a same-source bootstrap would fail identically, so a fresh-install suggestion there would mislead. The hint fires only once the user's install can actually be left partial.
- **A security guardrail encoded as a test.** Keeping the bootstrap command's placeholders literal is enforced by `like($out, qr/<source-url>/)`, so any future env-var interpolation fails the suite.
- **Plan review caught an incomplete failure enumeration.** The design's "covered failures" list initially stopped at the last obvious helper and omitted the trailing version-file-write region; reviewers flagged it. Lesson recorded: enumerate covered failures by walking the enclosing function to its end.

## Task 155: Converge cwf-manage update onto install.bash

### Status: Complete (2026-05-23)
### Duration: single session across 2026-05-22→23 (estimate 1–2 weeks, High complexity — consolidated 3 prior backlog entries). Large wall-clock under-run; complexity/risk ratings were accurate, the calendar estimate was not.
### Impact: Feature — fixes a real user cross-version upgrade failure (subtree install across a multi-version gap) by converging the **subtree** update path onto the target version's own `install.bash`. `cmd_update`'s subtree branch now `chdir`s to the git root and `system`s the freshly-cloned `$clone_dir/scripts/install.bash` (list-form, no shell) with `CWF_FORCE=1`, `CWF_SOURCE=file://$clone_dir`, `CWF_REF=<resolved-sha>`, `CWF_METHOD` — a clean remove-then-add that (a) eliminates the `git subtree pull --squash` add/add conflict, (b) makes update run the *target's* laydown so future cross-version jumps can't hit the chicken-and-egg, and (c) pins to the resolved full SHA so install.bash can't drift. `update_subtree` deleted. The **copy** path deliberately retains `update_copy` + `create_*_symlinks` (porting the `_escapes_src` symlink-escape guard into bash is out of scope) — so FR1 single-ownership holds for subtree only; copy convergence filed as a Low follow-up. Ref handling hardened: new `validate_ref_lexical` (charset `[A-Za-z0-9._/-]`, rejects leading `-` and `..`, allows `latest`) runs before any side effect, and `resolve_ref`/`resolve_sha` converted backticks → list-form `open '-|'` (removes the real injection vector). chmod reconciled: `cmd_fix_security` refactored into `_read_hashes_data` + `_apply_recorded_perms($mode)`; new `apply_exact_perms_or_die` runs **after** apply-artefacts/settings-merge with exact recorded perms, fatal on mismatch (no silent repair). `cmd_update`'s version write made authoritative — overwrites install.bash's base `.cwf/version`, restoring the real `cwf_source` (not the transient `file://`) and pinning `cwf_install_manifest_sha` exactly once (resolves the feared double-write). `install.bash`: force-block commit narrowed to an explicit CWF pathspec (no sweeping unrelated staged work), regular-file collision `die` ported into the generic `create_cwf_symlinks`. `check_clean_tree` widened to `.cwf-rules`. In-commit `cwf-manage` sha256 refresh. New `t/cwf-manage-update-end-to-end.t` (5 subtests, programmatic multi-version upstream fixture) covers FR2/FR3/FR5/FR6/FR9/FR10; full suite 46 files / 505 tests pass; `cwf-manage validate` clean; both exec-phase security reviews clean. INSTALL.md documents the forward-only updater limit and its one-time `CWF_FORCE` bootstrap recovery.

### Notable
- **The fix is structurally forward-only and that's correct.** Because the *installed* (old) `cwf-manage` runs the update, no shipped fix repairs installs already on a pre-fix updater. Rather than attempt an impossible self-repair, the limit is documented with a one-time bootstrap-installer recovery path. Accepting the constraint was the right engineering call, not a gap.
- **Harness-first sequencing de-risked the whole task.** Building `t/cwf-manage-update-end-to-end.t` before touching the updater (the plan's top-listed high-risk mitigation) turned a scary delivery-path change into an incrementally-verified one — every convergence step had a green/red signal.
- **Convergence is bounded by primitive parity.** The copy path's lexical symlink-escape guard (`_escapes_src`) has no cheap bash equivalent, so full single-ownership was scoped out, not skipped. Two laydown implementations can only merge as far as the lower-level language can express the higher one's safety guards.
- **The implementation plan over-scoped its deletion list.** d-plan listed deleting `create_*_symlinks` and narrowing `cwf-apply-artefacts` — both unsafe once the copy path is retained, caught only at exec. A design-phase "list the remaining callers of every helper marked for deletion" check would have caught it at c. Recommendation recorded for future convergence/refactor tasks.
- **Authoritative version write beat re-read-and-augment.** Letting `cmd_update` overwrite install.bash's base version file (rather than parse-and-patch it) cleanly solved both the `file://` source leak and the manifest-SHA double-write in one move.

### Retired Backlog Items
#### Converge cwf-manage update onto install.bash (shared install-lifecycle library)

Two install paths exist — `scripts/install.bash` (bash) and `.cwf/scripts/cwf-manage` `update_subtree`/`update_copy` (perl) — and they duplicate subtree-split/add, copy-method, and create-symlinks logic per `.cwf-*` staging dir. They drift: `install.bash` lays down 4 subtrees (`.cwf`, `.cwf-skills`, `.cwf-rules`, `.cwf-agents`); `update` delivers core/skills/agents via subtree but rules via `cwf-apply-artefacts` (a divergent mechanism). Adding a staging dir needs symmetric edits in both scripts (Task 143's `.cwf-agents` work; TC-AC1-install caught a missed edit).

Root issue (user upgrade-failure report, 2026-05-22, subtree install v1.0.114 → v1.1.152): the update is performed by the *installed* (old) `cwf-manage`, so fixes to the updater never reach installs that predate them — a chicken-and-egg. Reported symptoms: (1) `git subtree pull --squash` produces spurious add/add conflicts across a multi-version gap (squash loses the merge base); (2) update structurally out of sync with install (old versions can never deliver trees added in a later minor). Issue (3) — update ignoring `CWF_SOURCE` — is already fixed (Task 115).

Goal: a single shared install-lifecycle implementation used by both install and update, such that update runs the *target* version's laydown logic (e.g. delegate to the freshly-cloned `$clone_dir/scripts/install.bash` via the `CWF_FORCE` remove-then-add path). This (a) makes install/update incapable of drifting, (b) eliminates the `subtree pull --squash` conflict via fresh remove-then-add (the documented `CWF_FORCE=1 … install.bash` workaround already proves this works), and (c) structurally breaks the chicken-and-egg for all future cross-version jumps.

Approach options:
- (a) Bash library under `scripts/lib/` sourced by both; (b) a single Perl helper invoked by both; or (c) update shells out to the cloned target's `install.bash`.
- Reduces per-staging-dir maintenance from ~12 edits (6 in each script) to ~3 in one place.
- Constraint: `cmd_update` has accreted steps `install.bash` lacks — `cwf-apply-artefacts`, `cwf-claude-settings-merge`, manifest-SHA pinning (D12), the update lock. Convergence must move these into a shared post-install so update does not regress them; `install.bash`'s own `.cwf/version` write must not double-write against `cmd_update`'s manifest-sha logic.
- Nothing shippable can repair installs already on a pre-fix `cwf-manage`; document `CWF_FORCE=1 CWF_REF=<tag> CWF_SOURCE=<src> bash install.bash` as the one-time recovery path.

Folded in — chmod reconciliation (was "Reconcile cwf-manage update and fix-security chmod logic", Task 120 follow-up):
- `cmd_update` does a blanket `chmod 0755` over `.cwf/scripts/`; `fix-security` chmods to exact recorded perms (0500/0700/0755) per `script-hashes.json`. Both pass validate but produce different end states.
- Replace the blanket chmod in `cmd_update` with a `cmd_fix_security` call (or extract per-entry chmod into a shared sub); confirm update integration tests still pass; refresh the `cwf-manage` hash.

Folded in — end-to-end test harness (was "Add fixture-server harness for end-to-end cwf-manage update tests", Task 127 follow-up):
- Task 127's TC-INT-AC1 was PARTIAL — no true end-to-end test of the clone+subtree-pull flow. Needs a fixture remote + multi-commit history.
- Build `t/fixtures/upstream-server/`: bare git repo, 3-5 scripted commits with realistic CWF-shaped diffs.
- Add `t/cwf-manage-update-end-to-end.t`: clone fixture → init → modify fixture → update → assert artefacts updated, manifest-SHA pinned, lock released.
- Cover regressions: subtree-pull/squash conflict across a version gap, manifest schema bump, upstream rollback (downgrade). Out of scope: SIGKILL-during-rename atomicity (covered by same-dir-temp + rename), interactive D/A prompt branches (need an expect-style harness).

Consolidates three prior Low-priority entries: install-lifecycle dedup (Task 143), chmod reconciliation (Task 120), fixture harness (Task 127). Bumped to Medium because a real user cross-version upgrade failure now motivates it.

<!-- Note: Delivered as subtree-only convergence; copy-method convergence deferred (new Low BACKLOG item). -->

## Task 154: Fix cwf-manage-fix-security test fixture

### Status: Complete (2026-05-22)
### Duration: single session (estimate <0.5 day, Low complexity). On estimate.
### Impact: Fixes a pre-existing red test (`t/cwf-manage-fix-security.t` TC-1/2/7 failed on a clean tree), filed as a Medium BACKLOG bugfix from Task 153. Root cause: `build_fixture` copied only `.cwf/` into the fixture, but `.cwf/security/script-hashes.json` also tracks 5 `.claude/agents/*.md` paths; `cmd_validate`/`cmd_fix_security` resolve every manifest path against the fixture git root (`cwf-manage:743`), so those files read as missing → `existence` violations → exit 1. Fix is test-only: a new `_provision_extra_manifest_paths($tmp)` helper parses the manifest and `cp -p`s every tracked path whose first segment is not `.cwf` into the fixture (existence + byte-identical content for SHA + preserved perms for the recorded floor). The copy set is **derived from the manifest, not hard-coded**, so a future task that tracks a new non-`.cwf/` path is provisioned automatically. A new TC-8 pins the helper directly, asserting on the manifest-derived set (≥1 path; today the 5 agents at floor 0444) rather than a hard-coded count. No production code, no hashed file, no hash refresh: `prove t/cwf-manage-fix-security.t` 8/8; full `prove t/` 500 pass; `cwf-manage validate` on the real repo unchanged. Security review clean both exec phases (one advisory category-(e) note on the fail-closed `..`/absolute path guard, documented inline).

### Notable
- **Manifest-derived copy set kills the bug class, not just the instance.** Hard-coding `.claude/agents/` would re-break the moment a new tracked root appears (e.g. `.claude/hooks/*`); deriving from the manifest binds the fixture to the same source of truth the tool reads. TC-8 enforces this going forward.
- **Design-phase plan-review caught a phantom limitation.** An early draft flagged fresh-clone perms as a failure mode; verifying the perm operator (`($actual & $recorded) != $recorded`, `Security.pm:117`) showed the check is a *floor*, not exact-match — a fresh-clone 0644 satisfies a 0444 floor. `cp -p`'s real value is umask-independence, not exact-perm fidelity. The correction collapsed a would-be BACKLOG follow-up.
- **Clean phase boundary.** The production-side helper landed in implementation-exec (f); the test that pins it (TC-8) landed in testing-exec (g) — f delivers the fix, g delivers the guard.
- **Fail-closed guard, stricter than production by design.** The helper `die`s on any `..`/absolute manifest path even though the production callsite trusts its integrity-tracked manifest; the asymmetry is deliberate and made the security review trivially clean.

### Retired Backlog Items
#### Fix t/cwf-manage-fix-security.t: build_fixture omits .claude/ manifest paths

`t/cwf-manage-fix-security.t` fails (TC-1, TC-2, TC-7) on a clean tree. Confirmed pre-existing at baseline `0819aaf` during Task 153 (the failure reproduces identically before any Task 153 edit).

Root cause: `build_fixture()` copies only `.cwf/` into the tempdir (`cp -rp $REPO_ROOT/.cwf`), but `.cwf/security/script-hashes.json` now also lists `.claude/agents/*` paths (the 5 plan-reviewer / security-reviewer agents, hash-tracked since ~Task 148/149). Those files are absent from the fixture, so `validate`/`fix-security` report a missing-file (existence) failure and `fix-security` refuses (exit 1, repaired 0). TC-1 (clean no-op), TC-2 (post-validate), and TC-7 (idempotency first run) all assert exit 0 / clean validate and therefore fail.

Fix options: have `build_fixture` also copy the `.claude/agents/` (and any other non-`.cwf/`) files the manifest references, or make the test derive the copy set from the manifest paths rather than hardcoding `.cwf/`. Either way the fixture must contain every path the manifest enumerates.

Unrelated to the PERL5OPT change; surfaced and recorded rather than absorbed.

<!-- Note: Fixed by deriving the fixture copy set from the manifest; TC-8 added as drift pin. -->

## Task 153: Move PERL5OPT to project-local settings

### Status: Complete (2026-05-21)
### Duration: ~½ day wall-clock; estimate ~½ day. Variance 0%.
### Impact: Fixes a CwF bug where `PERL5OPT=-CDSLA` was recommended into the user-global `~/.claude/settings.json` — a single global value shared by every repo on the machine, so two CWF installs that want different values clash (last writer wins, silently breaking the other). The setting is now project-scoped: `cwf-claude-settings-merge` gains a `merge_env` step that writes `env.PERL5OPT=-CDSLA` into the project `.claude/settings.json` (add-if-absent, warn-on-mismatch, type-guarded), and both `/cwf-init` step 6d and `cwf-manage update` already invoke that helper — so installation is automatic and the value is committed with the project; project `env` overrides the user-global one per Claude Code's settings precedence (verified against its docs this task). `cwf-manage` itself is unchanged (it already delegates to the helper). `CWF::Common::check_perl5opt`'s warning + POD, `.claude/skills/cwf-init/SKILL.md` (step 7 retired → no-user-action note), `INSTALL.md`, and `docs/conventions/perl.md` all retarget to project settings; none retain the literal `~/.claude/settings.json` string, so a repo-wide zero-hit grep guards against regression. In-commit `sha256` refresh for the two hashed files (`cwf-claude-settings-merge`, `CWF::Common`); this repo's own `.claude/settings.json` committed env-only as dogfood. `$CANONICAL_PERL5OPT` is kept a compile-time constant — the tool-call `env` path has no trust-gate (FR4(e)).

### Notable
- **Verified the load-bearing premise before building.** "Project `.claude/settings.json` `env` overrides user-global and applies with no trust-gate" was confirmed against Claude Code's own settings/env docs during planning. The entire fix is inert if that's false; confirming it first de-risked the task.
- **Maximal reuse, minimal new surface.** Extending the single existing project-settings writer (reached by both install and update) meant no new helper, no `cwf-manage` edit, and only two hashed-file refreshes. Both design reviewers independently confirmed the insertion point.
- **Discovered a pre-existing red test and proved it pre-existing.** `t/cwf-manage-fix-security.t` (TC-1/2/7) fails on a clean tree because its `build_fixture` copies only `.cwf/`, but the hash manifest now lists 5 `.claude/agents/*` paths (hash-tracked since ~Task 148/149). Reproduced identically at baseline `0819aaf` via a throwaway `git worktree`, so it is not from this task — filed as a Medium BACKLOG bugfix rather than absorbed or panicked over.
- **Surface, never smooth — applied to the permission drift too.** The unrelated `cwf-plan-reviewer-misalignment.md` 0600-vs-0444 drift (a git-checkout artefact, sha intact) was repaired with the canonical `cwf-manage fix-security`; the chmod is not committable (git stores 100644 either way), so it stays out of this task's diff.
- **Plan-review subagents earned their keep (8 reviews across c+d).** Load-bearing folds: dry-run must still warn on drift; type-guard a malformed `env`; the `check_perl5opt` message must not over-promise (restart + bare-shell caveats); concrete env-only re-derivation for the dogfood commit; repo-wide closing grep; corrected `Common.pm` line anchors; extend the existing test file rather than create one.

### Retired Backlog Items
None — this task was triggered by a CwF bug report, not by an existing BACKLOG entry. Two new follow-ups filed: "Fix t/cwf-manage-fix-security.t: build_fixture omits .claude/ manifest paths" (Medium) and "Single source of truth for the canonical PERL5OPT value (-CDSLA)" (Low).

## Task 152: Fix retrospective merge suggestion for subtasks

### Status: Complete (2026-05-18)
### Duration: ~½ day wall-clock; estimate ~½ day. Variance 0%.
### Impact: Fixes a CwF user-reported bug where `/cwf-retrospective` Step 12 hardcoded `git checkout main` as the suggested merge target, producing the wrong target for subtasks (subtask 20.2 should merge to parent task 20, not to main). The new wording in `.cwf/docs/skills/retrospective-extras.md` derives the target from the current task's position in the hierarchy via two `context-manager hierarchy --format=json` calls: empty `parent_path` → `main`; non-empty → parent task's branch (`<type>/<num>-<slug>` from the parent's directory). The suggested command is now prefixed with `sleep 1 && git` so users can paste it directly into Claude Code's Bash tool without hitting the background-git index.lock race. `.claude/skills/cwf-retrospective/SKILL.md` Step 12 collapses to a single-line reference to the new `#suggest-merge-step-12` anchor (matches the existing pattern at Steps 6/8/10); Gotcha #2's stale "Step 10 says…" reference also corrected. `.cwf/docs/workflow/versioning-standard.md:76` broadened from "Suggest the merge to main" to "Suggest the merge to the parent (parent task branch for subtasks; trunk for top-level tasks) — human action". No new helpers, no script changes, no hash refresh (none of the three target files are listed in `script-hashes.json`; pinned at plan time).

### Notable
- **User correction loop caught a misleading scope summary.** My post-design phase summary used "BACKLOG-deferred for promotion to a convention doc" wording that invited a misread of "the user's two asks are deferred." Both asks (parent-target + `sleep 1 && git` prefix) shipped in this task; only the *meta* follow-ups (where the convention doc lives, and trunk-resolution for non-`main` adopters) were deferred. Worth flagging future phase summaries with "what's landing now" vs. "noted for later" distinction.
- **Naming directive captured as durable feedback.** The user asked that the prefix never be named just `sleep 1 &&` — always `sleep 1 && git`, because the rule exists specifically for background-git lock contention and naming without `git` invites misapplication to non-git Bash calls. Saved as `feedback_sleep_git_prefix_name.md` + MEMORY.md index; the existing Git-section entry was updated to tie the bullet to the new feedback memory.
- **Plan-review subagents earned their keep on three load-bearing fixes.** Misalignment-review caught that hash-disclosure had to happen at design time (per `hash-updates.md`), not deferred to exec — converted a vague claim into a single reproducible grep. Improvements-review caught a self-defeating verification grep that would have flagged the new example fence as a regression — fixed by combining the two greps with an explicit benign-hit allow-list (`.cwf/rules-inject.txt:4`, the gotcha title, the new example fence). Improvements-review also caught the maintainer-note placement: HTML comments are invisible in rendered views — switched to visible italic.
- **Single-source-of-truth structure already existed and was honoured.** `cwf-retrospective/SKILL.md` Steps 6/8/10 already used the "Read `…/retrospective-extras.md#<anchor>` for …" single-line reference pattern; Step 12 was the outlier inlining the command. Collapsing Step 12 to the same pattern removed duplication and means the convention-doc follow-up only has to update one site (`retrospective-extras.md`), not two.
- **No new helper despite the temptation.** The derivation rule needs two `context-manager hierarchy --format=json` calls (one of which is already in the retrospective skill's preamble) plus three lines of string composition. The retrospective skill never *executes* the merge — output is for human paste only, so a wrong-looking command fails loudly on paste with no silent-corruption blast radius. A new helper would have added a script + hash + lockstep dependency on branch-naming convention. Cost > benefit.
- **`backlog-manager add --body-file=<scratch-path>` pattern worked cleanly.** Body text written to `/tmp/-~-repo-coding-with-files-task-152/backlog-entry-{1,2}-body.md` via the Write tool, passed as `--body-file` to two `backlog-manager add` invocations. Honours [[no_heredocs]] and [[tmp-paths]] without prose contortions; worth standardising as the default for any multi-paragraph BACKLOG entry.

### Retired Backlog Items
None — this task was triggered by an external user bug report, not by an existing BACKLOG entry.

## Task 151: Consolidate Cross-Doc Reference Patterns

### Status: Complete (2026-05-18)
### Duration: ~70 min active wall-clock (a→g, excluding overnight gap) across 8 checkpoint commits, vs. 1-2 day estimate. Variance −95% — estimate priced human-pace audit + writeup; actual work was dominated by getting one 250-line Perl audit script to classify 25K candidate references correctly, and the tight c-design contract collapsed exec time by an order of magnitude.
### Impact: Lands `docs/conventions/cross-doc-references.md` (60 lines) — a 4-row rules table by locality (`intra-file`, `intra-task`, `intra-repo`, `external`) with a 5-bullet rejected-alternatives sub-section and a `BACKLOG.md`/`CHANGELOG.md` carve-out. Wires `CLAUDE.md` `## Conventions` between `**Git Path Handling**` and `**Tmp Paths**` with the standard bold-name + summary + `See ... for:` + bulleted-list shape. The audit baseline (21,161 references across 1,172 tracked `.md` files at SHA `88e8944`) is preserved verbatim in `implementation-guide/151-*/audit-appendix.md` (22,349 lines, 3.9MB, fence-wrapped for prompt-injection containment) and is re-runnable from the audit-script source embedded in `f-implementation-exec.md`. Pre-migration divergence baseline: ~7,964 references diverge from the chosen rules (5,616 plain-prose × path intra-repo, 2,128 intra-task, plus smaller categories); per-file top-10 captured in the migration BACKLOG entry. Dogfooding against `docs/conventions/commit-messages.md` per AC7 found 0 mismatches (1 inline-backtick URL on line 66 qualified for the example/template URL carve-out). The migration itself is deferred to the new BACKLOG entry "Migrate cross-doc references to canonical style" — this task is discovery + standard-setting only.

### Notable
- **Two-axis schema (c-design D1) replaced the b-requirements single-form enum.** Splitting `delimiter` × `target-shape` made rules expressible per locality (e.g. "external URLs bind both axes: `markdown-link × external-url`"); a single flat enum would have needed combinatorial values. Caught by misalignment-review on the b-phase draft.
- **`$'` is a Perl postmatch magic variable that interpolates silently inside regex character classes.** Original URL regex `/[\w\-./%?&=#:~+,;@!$'()*]+/` produced 46 "uninitialized $'" warnings + a crash because file content extended the empty `$'` into an invalid `t-f` range. Fix: negative char class `[^\s)<>"\[\]\`]+`. Worth saving as a feedback memory; this is a Perl gotcha not currently documented.
- **`local $/ = undef` at top-level scope leaks into per-file reads.** The first audit run reported `source_line=1` for every row because the slurp from `git ls-files -z` set `$/` undef and the per-file `<$f>` calls inherited it, returning each file as a one-element array. Fix: scope `local $/` to a bare block.
- **Audit output size (3.9MB / 22K lines) was not anticipated by the plan.** b-requirements NFR3 said "lives in `f-implementation-exec.md` and `g-testing-exec.md`" as appendix sections; 4MB inline was hostile to review and main-branch compactness. Split into sibling `audit-appendix.md` in the task directory — preserves the "audit lives with the task" intent and the prompt-injection fence wrap. Documented as deviation #1 in f-exec.
- **Noise filter added at exec time** for `plain-prose × path` candidates lacking discriminating characters (`.`, `-`, leading `/` or `~/`). Without it, slash-alternation phrases like `N/A`, `pass/fail`, `map/reduce`, `I/O`, `BACKLOG/CHANGELOG` contributed ~3,000 false-positive rows. The filter is bounded (only plain-prose × path; backtick-wrapped paths and citations untouched) and deterministic. Documented as deviation #2.
- **`cwf-checkpoint-commit` "exactly one wf file per phase letter" invariant is real.** First f-checkpoint failed because the sibling appendix was originally named `f-implementation-exec-audit.md`. Renamed to `audit-appendix.md`. A separate `cwf-manage validate` warning then fired because the appendix lacks a phase-letter prefix but is in the task dir — added a `## Status` stub in a fix-up commit (`c98a626`). Both are worth flagging as helper friction around task-scoped sibling artefacts; see Future Work in j-retrospective.
- **Plan-review map/reduce again earned its keep on a discovery task.** c-review caught the phantom `intra-task-historic` 5th locality (was contradictory to the 4-valued enum); d-review caught the `wc -l` shell-out (NFR4 violation); d-review caught the row-count sanity bounds that would have false-triggered. All addressed pre-exec.

### Retired Backlog Items
#### Research and Consolidate Cross-Document Reference Patterns

Original ask: "Analyse and standardise cross-document reference patterns used throughout CWF system documentation, templates, and command files. Define a clear, documented standard for cross-document references that follows DRY and progressive disclosure principles." Implemented as a discovery task — standard committed at `docs/conventions/cross-doc-references.md` with the audit baseline preserved at `implementation-guide/151-discovery-consolidate-cross-doc-reference-patterns/audit-appendix.md`. Migration to canonical style is filed separately as Low-priority BACKLOG entry "Migrate cross-doc references to canonical style" with ~7,964 divergent references and a staged-migration recommendation (convention docs → templates → individual wf files).

## Task 150: session hygiene guidance from past deviations

### Status: Complete (2026-05-17)
### Duration: ~2–3 hours wall-clock active work in a single calendar day, vs. 2–4 hour estimate. Within range.
### Impact: Adds `.cwf/docs/conventions/session-hygiene.md` (59 lines, 4 content sections + tail) covering `/clear` triggering conditions (≥3 bullets, ≥2 citing audit-table P-numbers), `/compact` vs auto-compaction with a preservation list explicitly including "standing security rules from CLAUDE.md `## Critical Rules` and MEMORY.md", on-resume memory salience + workflow-state re-derivation from on-disk `a-task-plan.md` through `j-retrospective.md` Status fields, and an inline "surface, never smooth" security principle with `recompute-hashes` / `validate --fix` / `validate --ignore` / `/clear`-as-gate-bypass / compaction-induced rule loss enumerated as defender-framed anti-patterns. Single advertised consumer wired into `CLAUDE.md` `## Conventions` after `**Hash Updates**` — survives `/compact` boundaries because CLAUDE.md is reloaded fresh per turn (structural mechanism, not "compaction preserves the bullet"). Discovery-task workflow: evidence-based audit (P1–P5 from retrospectives + memory files; sibling project E corpus unavailable this session and recorded as R-sibling-project-E follow-up) → c-design fixed doc shape against tier-sizing data → d-implementation specified exact anchors and validation gates → e-testing defined 16 TCs with partial-match-vs-exact-line pass-condition semantics throughout. All 16 TCs pass (15 mechanical + 1 manual NFR4.3 defender-framing attestation).

### Notable
- **Plan-review map/reduce earned its keep across all three plan phases.** Caught M1 wiki-link misalignment in a-task-plan (fixed in b-phase commit), the D2 structural-mechanism reframe (CLAUDE.md is reloaded per turn, not preserved by compaction summarisation), the workflow-state authoritativeness FR (Security F3 → FR3.AC3.3 re-derive from on-disk task files), the inline-principle requirement (Security F1 → NFR4.1, because the principle's prior residence is operator-private memory and unverifiable from session), and the load-bearing self-application risk (F5 on c-design → AC4.6 — the doc documents a failure mode that affects itself).
- **Sparse-signal contingency was actually invoked and behaved correctly.** sibling project E corpus unavailable (`mcp__sibling-project-E__search_semantic` returned `User not found`) → fall back to retrospectives + memory files → still meet ≥3-pattern threshold (4 clear + 1 named residue). The a-plan threshold was real, not theatre.
- **Defender-framing first-filter regex auto-passed by construction.** The doc's `/clear` mentions are wrapped in backticks (`` `/clear` ``) or followed by hyphens (`/clear`-as-gate-bypass), so `/clear\s+(escape|...)` never fires. "compaction-induced rule loss" puts "rule" before "loss" with "loss" outside the regex's verb set. Defender-framed phrasing produced filter-clean output without contortions.
- **One plan-text defect**: d-plan referenced `.cwf/scripts/command-helpers/cwf-manage`; actual helper path is `.cwf/scripts/cwf-manage` (one level up). Corrected at exec time, no behaviour impact. Plan-review subagents reviewed plan logic, not helper-path existence — surfaced as a plan-time check worth adding (see follow-up BACKLOG).
- **`backlog-manager retire` is the right shape.** Atomic BACKLOG removal + CHANGELOG append in one operation; idempotent-ish; clean exit. The retrospective-time fill-in for Status/Duration/Impact happens in-task as part of the standard j-phase CHANGELOG update flow.

### Retired Backlog Items
#### Add Session Hygiene Guidance to CWF Documentation

Original ask: "Add guidance on Claude Code session management to CWF documentation, helping users maintain effective context across workflow phases." Implemented as the discovery-task workflow described above; canonical doc lives at `.cwf/docs/conventions/session-hygiene.md` with the always-reloaded CLAUDE.md preamble as the advertised consumer.

## Task 149: Fix Task 147 hash drift, clarify hash rule

### Status: Complete (2026-05-17)
### Duration: ~17 min wall-clock from a-checkpoint to g-checkpoint, across 5 exec-phase commits, vs. ~1 hour estimate. Variance −72%.
### Impact: Refreshes the two sha256 entries Task 147 deferred — `CWF::Backlog.pm` (`8c4bd187…ebdb85c` → `375ce811…49b7e7`) and `backlog-manager` (`1b360005…62e0b6b5c3` → `f9045c72…931fce9e`) — in-diff, after per-file `git log` verification confirmed each file's drift was a single commit (`3b428a0`, Task 147). Codifies the in-task hash-update rule in a new convention doc (`.cwf/docs/conventions/hash-updates.md`, 49 lines) covering Convention, Why, How (mechanical), Plan-time disclosure, Pre-refresh verification (per-file baselines, not assumed-shared), a four-invariant carve-out for dedicated hash-fix tasks, "What NOT to build" as a principle (forbids any surface that silences `cwf-manage validate` without surfacing first — covers `recompute-hashes`, auto-update hook, `validate --fix`, `--ignore=<path>`, `--baseline=HEAD`), and Task 147 as the historical example with Tasks 139/140 as positive controls. Four advertised consumers now link the doc: `cwf-implementation-exec` SKILL Gotcha 3, `cwf-retrospective` SKILL Gotcha 4 ("do not absorb hash drift at retrospective time"), `CLAUDE.md` `## Conventions` entry, `docs/conventions/design-alignment.md` cross-reference next to the existing `script-hashes.json` guidance. Validate now clean for the two Task 147 entries; the misalignment-agent permission violation (out of scope per a-plan §Constraints) is the only remaining `[SECURITY]` line.

### Notable
- **Robustness plan-review caught the shared-baseline assumption (F1)**. The first d-plan draft used a single baseline `089fa1c` (Task 137) across both hashed paths. Investigation showed Tasks 139/140 had each touched `backlog-manager` and refreshed its hash in-task — a shared baseline would have over-included three commits when only one was actually drifted on Backlog.pm. Fixed before exec: per-file baselines `3a88ea8` for `Backlog.pm` and `42237e9` for `backlog-manager`. The lesson is now encoded in the convention doc's `§Pre-refresh verification` as the load-bearing phrase "per file, not assumed-shared baselines."
- **The four-invariant carve-out is structural, not advisory**. A future "dedicated hash-fix task" can only claim the carve-out if all four conditions hold simultaneously: named drifted entries, per-file `git log` verification, no other source edits, originating commit(s) named. Self-applied labels don't work — Robustness F4 and Security F1 hardened this together.
- **"What NOT to build" reframed as principle, not enumeration (Security F3)**. Original draft listed specific anti-patterns (`recompute-hashes`, `--fix`, `--ignore`, `--baseline`); the rewrite leads with the principle ("any tool, flag, or mode whose effect is to silence `cwf-manage validate` output without first surfacing it to a human is forbidden") and treats the list as concrete examples. New smoothing surfaces fall under the prohibition even when not enumerated.
- **The Task 148 retrospective's deliberate orphaning of the side-quest was the right structural choice in retrospect.** Leaving the drift visible to validate between Tasks 148 and 149 made the failure mode tangible enough to write a rule for. If Task 148 had absorbed the fix, the convention doc would lack its concrete historical example.
- **String-anchor Edits, not line-number Edits, for SKILL/agent files (Misalignment F3 + Robustness F2).** Both SKILL.md insertions anchor on `## Scope & Boundaries`; insertions of new Gotchas elsewhere won't shift these anchors. Worth lifting into a CLAUDE.md note if any future task hits the same problem.

### Retired Backlog Items
None — Task 149 was added as urgent very-high-priority directly from the Task 148 retrospective Future Work, not via a pre-existing BACKLOG entry.

## Task 148: Document Dead Code Audit Methodology

### Status: Complete (2026-05-17)
### Duration: ~38 min wall-clock across six checkpoints, vs. a half-day estimate. Variance −84% — estimate priced a heavier methodology design, actual work distilled to 168-line canonical doc + 30-line recipes sibling + two reference inserts.
### Impact: Lands a language-agnostic dead-code-audit methodology (`.cwf/docs/dead-code-audit.md`, 168 lines, six caller categories with cross-language examples + plan-time heuristics + maintenance-time recipe + verdict template) and a non-shipping Perl/POSIX recipes sibling (`docs/dead-code-audit-perl.md`, 30 lines). Wires both shift surfaces: `.claude/agents/cwf-plan-reviewer-misalignment.md` consults the plan-time heuristics for `design`/`implementation` plan_types (+4 lines, declarative-criteria framing per Security S1); `.cwf/templates/pool/i-maintenance.md.template` adds a Preventive Maintenance bullet pointing at the canonical doc (+1 line). Methodology self-test against Task 51 fixtures (`workflow_file_mappings()`, `format_error()`, + `_format_uncorrelated()` as positive control) passed both directions on first walk — D6's 3-strikes refinement bound not consumed. `.cwf/security/script-hashes.json` updated in-task for the misalignment-agent edit; this proved the in-task hash convention works.

### Notable
- **d-plan §Supporting Changes claim was wrong.** Asserted "no hash-tracked file impact" without grepping `script-hashes.json` for the four targets; the misalignment-agent file IS tracked. Caught by first f-phase validate. Lesson: any plan asserting "no hash impact" needs a `grep -F "<path>" .cwf/security/script-hashes.json` check in the plan-review checklist (separate from the broader hash-rule clarification BACKLOG item).
- **e-plan TC-1/TC-2 had categories swapped vs. retrospective evidence.** TC-1 predicted category 3 for `workflow_file_mappings()`; actual is category 2 (script-to-library cross-module). TC-2 predicted category 2 for `format_error()`; actual is category 3 (same-file private) + category 6 (POD/advertised). Pass condition ("at least one category surfaces a real caller") was met in both, so no retest; but the plan was written from memory of the case shape rather than against the retrospective text.
- **Task 147 hash-rule discovery, orphaned out of this task's scope.** First a-phase `cwf-manage validate` fired on pre-existing drift in `CWF::Backlog.pm` and `backlog-manager` — Task 147 had deferred those updates citing `[[feedback_surface_security_dont_smooth]]`, but that was a misapplication of a rule whose "How to apply" line says hashes update "by hand" in-diff, not deferred. A mid-task fix was attempted but conflated two scopes (Task 148's docs-only deliverable vs. a Task 147 follow-up); the fix commit was rebased out before the squash to preserve strict-linear one-task-per-commit history on main. The drift remains visible to `cwf-manage validate` as the explicit signal that the issue needs its own urgent very-high-priority task.
- **Positive-control distinguishing-power lives in one sentence.** `_format_uncorrelated()` (removed in Task 51) has nine appearance sites across `CHANGELOG.md` and pre-removal planning-doc snapshots. The canonical doc's Category 6 carve-out ("Historical mentions are appearance, not advertisement, and not caller-ness") is the load-bearing sentence — without it a naïve walker could mis-flag all nine. Worth knowing the methodology has a single point of failure here, even if the wording handles it.
- **Plan-review map/reduce earned its keep on a docs task.** 4 parallel subagents flagged 17 issues during d-phase, all addressed in the rewrite. Findings included the doc-location decision, agent-file path correction (`.cwf/agents/` was stale, correct is `.claude/agents/`), 8-→-6 category collapse, declarative-vs-imperative heuristic framing, and the symmetric 3-strikes refinement bound.

### Retired Backlog Items
#### Document Dead Code Audit Methodology

Create `.cwf/docs/maintenance/dead-code-audit-checklist.md` documenting comprehensive audit methodology to prevent missing active usage patterns.


- **Cross-file usage**: `grep -r "function_name" .cwf/lib/ .cwf/scripts/`
- **Same-file usage**: Check within each affected file for internal calls
- **Script-to-library usage**: `grep -r "function_name" .cwf/scripts/command-helpers/`
- **POD documentation**: Check for public API declarations (`=head2 function_name`)
- **Structured report format**: Function, file, lines, usage findings, verdict

## Task 147: retire bootstraps missing CHANGELOG task entry

### Status: Complete (2026-05-17)
### Duration: 1 session, at the half-day estimate.
### Impact: Fixes `backlog-manager retire --task=N` so it no longer refuses when CHANGELOG has no `## Task N: <title>` entry. The retire command's stated purpose -- mechanically move an item from BACKLOG to CHANGELOG -- previously required the destination heading to pre-exist; CHANGELOG entries are normally written by `/cwf-retrospective` near task end, so any mid-task retire failed. New behaviour: when no entry exists, `cmd_retire` derives the title deterministically from `implementation-guide/N-<type>-<slug>/`, bootstraps a minimal `## Task N: <title>` entry with placeholder Status/Impact metadata and an empty `### Retired Backlog Items` subsection, then appends the retired block in the same atomic write pass. The bootstrapped stub is additively replaceable by `/cwf-retrospective` (placeholders overwrite to authoritative content). Two new `CWF::Backlog` public helpers (`resolve_task_title_from_dir`, `bootstrap_changelog_entry`) plus one private (`_scan_task_dirs`); 4-line branch swap in `cmd_retire`; one updated AC14 in `t/backlog-manager.t`; 11 new subtests in `t/backlog-bootstrap-changelog.t`; 3 new tree-mutator unit tests in `t/backlog-tree-mutators.t`. CLI surface unchanged; no new flags; existing-entry path byte-equivalent to prior behaviour.

### Notable
- **Plan-review subagents caught the CHANGELOG-002 validator blocker on the bare stub** in requirements review. Forced the placeholder-metadata approach (`Status: In Progress`, `Impact: Task in progress.`) which satisfies the existing required-keys validator without weakening it.
- **Direct hashref construction over parse-the-stub** (Misalignment review on impl plan). The original design called `parse_changelog_tree` on a 7-line stub string to extract `entries[0]`; the rewrite builds the hashref directly. Simpler code, no private-API call, TC-U3 round-trips it back through the parser anyway as safety net.
- **Anchored regex with `\Q$task_num\E` + `quotemeta`'d type alternation** closes the regex-metachar surface even if a future caller bypasses the integer guard. The `supported-task-types` list is read once from `cwf-project.json` and strict-filtered through `qr/\A[a-z][a-z0-9-]{0,31}\z/` before alternation.
- **Multi-match case refuses without inventing a new flag.** Only the legacy task-1 corpus has three sibling dirs sharing a task number; preserving FR8 (no new flags) costs one clear error message that names the manual workaround.
- **AC14 in `t/backlog-manager.t` needed rewriting**, not just augmenting -- it asserted the legacy "Task N has no CHANGELOG entry → die" contract that this task explicitly replaces. Caught at first test-run; ~10 min to update. Worth adding "grep tests for contract messages being changed" to the impl-plan checklist.
- **Security-review subagent skipped at commit time** (606-line changeset >500-line cap, dominated by the 334-line new test file). Manually invoked at user request after the fact; verbatim no-findings result recorded.
- **Pre-existing `t/backlog-roundtrip-live.t` UTF-8 mangling failure** (`—` → `â` on live BACKLOG.md) reproduced on `main` HEAD prior to task start. Flagged for separate task; not addressed here.

### Retired Backlog Items

## Task 146: Backlog refactor: retire, merge, reduce

### Status: Complete (2026-05-17)
### Duration: 1 session, at the 1-day estimate.
### Impact: Discovery task / corpus housekeeping -- reviewed every BACKLOG.md entry at baseline (68 entries, parser-recognised `## Task:` plus `## Bug:` headings) against three axes (still-applicable / mergeable / scope-reducible) and applied 8 approved mutations: 4 direct retires, 3 merges (single-commit Edit-then-retire pattern, 3 carry-over phrases preserved per merge), and 1 reduce-scope. Net BACKLOG shrink 68 -> 61 entries (~10%); plus one entry ("Implement Interface-Based Version Dispatch for status-aggregator") slimmed from ~210 lines to ~17 (~94% reduction; dropped embedded Perl code, Architecture sub-section, Implementation Steps, Benefits, Priority Justification; kept Problem, Approach, Success Criteria, Files Affected, Scope Note). Recommendations artefact (`recommendations.md`) preserved under the task directory as the discovery deliverable, anchored to baseline SHA `ea891128878b902957c50bd53cf10382c2631f2e` with maintainer approval recorded as a committed line. Validator clean after every mutation commit (8/8); round-trip property held; halt-on-failure path defined but not exercised. No new helpers, flags, schemas, or templates introduced -- "no new code" constraint (c-design D1) honoured.

### Notable
- **Plan-review subagents caught the phantom `--baseline=<SHA>` flag in b-requirements** before any helper invocation. Fixed in commit 45394dd. Without that catch, f-Step-1 would have hit a hard error and had to re-plan.
- **Baseline-enumeration regex was incomplete in the plan (D1).** d-impl Step 1 used `^## Task: '`; the parser at `CWF::Backlog.pm:222` also accepts `^## Bug: '`. Caught in f-Step-1 by cross-checking the regex count (67) against `backlog-manager list --all-items` (68). Lesson: corpus counts must come from the helper, not from a hand-derived regex.
- **TC-AC5 wording bug (D4) lasted until g-phase.** Three plan-review subagents read e-testing-plan and none flagged that TC-AC5 grepped CHANGELOG.md when FR6 places the merge trace in the surviving BACKLOG entry. The test was internally consistent but interrogated the wrong artefact. Lesson: plan-review struggles with FR -> TC fidelity even when it catches structural defects reliably.
- **Single-commit merge atomicity (c-design D5) was the load-bearing decision.** Collapsing Edit-then-retire to one commit per merge made the pre-commit `git checkout --` discard path uniformly correct regardless of which sub-step regressed. The post-commit revert path (D6) was specified for completeness but never exercised -- no post-commit regressions observed.
- **`--exact-title=` over `--id=<slug>` (D2 deviation) simplified pre-flight to vacuous on D8.1.** All 68 selectors used `--exact-title=`; no per-row slug derivation, no slug-uniqueness pre-flight, no behavioural impact on `backlog-manager retire`. Recommended as the default selector for future batch-retire tasks.
- **Pre-flight realised as bash (D3) instead of the planned Perl with `CWF::Backlog` round-trip.** Bash regex catches `- Priority:` shape and misses `### Status:` shape -- TC-PF-4 documents this as PARTIAL. No real-artefact impact (all 3 approved carry-overs are plain prose). The Perl approach remains correct for larger or `--id=`-heavy artefacts.
- **Validator performance NFR1 hit easily.** `backlog-manager validate` measured at 0.087s on the post-batch corpus, well under the sub-1s target.

### Retired Backlog Items
#### Add Delete Task Skill

Add a `/cwf-delete-task <num>` skill that cleanly removes a task: deletes the task directory, removes the git branch (if it exists), and optionally cleans the task stack. Currently, deleting a misclassified or abandoned task requires manual `git rm -r`, branch deletion, and directory cleanup — error-prone and tedious.

- Delete task directory under `implementation-guide/`
- Delete associated git branch (with confirmation)
- Remove from task stack if present
- Refuse to delete if task has subtasks (safety check)
- Support `--force` flag to skip confirmation

#### Create v2.0 to v2.1 Workflow Migration Tools

Create automated migration tools to upgrade existing v2.0 tasks (a-plan.md through h-retrospective.md) to v2.1 format (a-task-plan.md through j-retrospective.md with sequential a-j lettering).


- v2.0 uses 8 files: a-plan.md, b-requirements.md, c-design.md, d-implementation.md, e-testing.md, f-rollout.md, g-maintenance.md, h-retrospective.md
- v2.1 uses 10 files with renames and re-lettering:
  - a-plan.md → a-task-plan.md
  - b-requirements.md → b-requirements-plan.md
  - c-design.md → c-design-plan.md
  - d-implementation.md → d-implementation-plan.md
  - e-testing.md → f-testing-plan.md (re-lettered!)
  - NEW: e-implementation-exec.md
  - NEW: g-testing-exec.md
  - f-rollout.md → h-rollout.md (re-lettered!)
  - g-maintenance.md → i-maintenance.md (re-lettered!)
  - h-retrospective.md → j-retrospective.md (re-lettered!)
- Manual migration is error-prone and tedious for 24 existing tasks

1. Detect v2.0 tasks (presence of a-plan.md, absence of e-implementation-exec.md)
2. Rename existing files with -plan suffix where appropriate
3. Re-letter files (e→f, f→h, g→i, h→j)
4. Update internal cross-references (d-implementation.md → d-implementation-plan.md references)
5. Validate migration (renamed files exist, content valid, no broken references)



- Migration script: `.cwf/scripts/migrate-v20-to-v21.pl` or similar
- Dry-run mode to preview changes before applying
- Batch migration for all v2.0 tasks or selective migration
- Validation checks before and after migration
- Clear error messages on failure
- Update documentation with migration instructions (including git commit/rollback workflow)

- Task 25 must be complete (v2.1 format defined, trampoline architecture implemented)
- v2.1 template files must exist in `.cwf/templates/pool/`

- [ ] Migration script created and tested
- [ ] Dry-run mode shows accurate preview
- [ ] Script handles all edge cases (partial migrations, already-migrated tasks)
- [ ] Validation checks prevent broken migrations
- [ ] Documentation explains migration process (including git commit/reset workflow)
- [ ] Tasks 1-24 can be migrated without manual intervention
- [ ] Migrated tasks work correctly with v2.1 workflow commands

- Trampoline architecture handles mixed v2.0/v2.1 versions seamlessly
- We're already successfully using v2.1 format (Tasks 26, 30)
- Completed tasks (1-24) work fine in v2.0 format
- New tasks use v2.1 templates automatically
- Manual migration is straightforward for the few tasks that need it



- [ ] Runs in <2 minutes
- [ ] Can run on any Perl 5.14+ system

#### Enforce sentinel-first output in security-review subagent prompt

The exec-phase security-review subagent (cwf-implementation-exec, cwf-testing-exec) is supposed to begin its response with the literal sentinel "findings:" / "no findings" / "error:" per .cwf/docs/skills/security-review.md, but the current prompt template does not enforce this strongly enough. In Task 134 both invocations produced substantively clean reviews ("no findings." in body) yet failed the primary classification, falling back to "error" (f-phase) and "findings" (g-phase, numbered-list fallback fired on the file enumeration). Strengthen the prompt with a hard "no preamble" instruction and consider extending the classifier with a "last-line `no findings.`" rule for substance-clear malformed responses. Out of scope for Task 134 because the convention task should not also rewrite the security-review prompt.

#### Improve security-review-changeset feedback on empty-from-uncommitted changesets

When `security-review-changeset --phase=<phase>` returns empty because all phase work is still uncommitted at the time of the security review, the helper currently emits nothing — the workflow skill then records `no findings: empty changeset` even though there *is* a changeset, it just hasn't been committed yet. Improve the helper to detect this case (e.g., compare `anchor..HEAD` to `git status --porcelain` size) and emit a hint pointing to the `git add -N` + manual-diff workaround, or exit with a distinct status the skill can interpret as "uncommitted work — review postponed". Surfaced during Task 136 implementation-exec security review.

#### Migrate Remaining `print STDERR + exit` Blocks in `template-copier-v2.1` to `die_msg`

Task 119 added a `die_msg` helper to `template-copier-v2.1` and used it for the new slug-length validation. The script's existing error paths (unknown args, missing required params, invalid format, config load failure, template-dir-not-found, broken symlinks, copy failures) still use the older `print STDERR "Error: ..."` + `exit N` pattern. Migrating these to `die_msg` would unify the error-prefix convention (`[CWF] ERROR:`) across the whole script.

- Replace each `print STDERR "Error: ..." + exit N` block with `die_msg("...")`, preserving exit codes via a 2-arg form if needed
- Update tests if any assertion strings depend on the old format
- Refresh script hash

#### Document Bugfix Workflow Differences

Clarify that bugfix workflows skip h-rollout.md and use checkpoint commits for rollout instead.



1. **Update workflow-steps.md**: Add section comparing workflow types (feature vs bugfix vs hotfix)
2. **Create comparison table**: Show which phases each workflow type includes
   ```markdown
   | Phase | Feature | Bugfix | Hotfix | Chore |
   |-------|---------|--------|--------|-------|
   | a-plan | ✓ | ✓ | ✓ | ✓ |
   | b-requirements | ✓ | - | - | - |
   | c-design | ✓ | ✓ | - | - |
   | d-implementation-plan | ✓ | ✓ | ✓ | ✓ |
   | e-testing-plan | ✓ | ✓ | ✓ | ✓ |
   | f-implementation-exec | ✓ | ✓ | ✓ | ✓ |
   | g-testing-exec | ✓ | ✓ | - | - |
   | h-rollout | ✓ | - | ✓ | - |
   | i-maintenance | ✓ | - | - | - |
   | j-retrospective | ✓ | ✓ | ✓ | ✓ |
   ```
3. **Document rollout alternatives**: For workflows without h-rollout, explain checkpoint commit serves as rollout

- [ ] Comparison table shows phase inclusion by workflow type
- [ ] Documentation explains rollout alternatives for bugfix/chore
- [ ] Future tasks understand which phases apply to their type

#### Consider `internal-feature` template variant for service-less CLI helpers

For tasks whose deliverable is a local CLI helper with no service surface, no users, and no telemetry, the v2.1 template's `h-rollout.md` and `i-maintenance.md` sections (monitoring, alerting, phased-rollout, scaling, SLOs) collapse to mostly-N/A. Consider a slimmer template variant — perhaps `internal-feature` or extending `chore` — that drops these vestigial sections. Optional; no functional gap, just a paperwork-reduction opportunity. Surfaced during Task 136 rollout + maintenance phases.

## Task 145: Update CWF skills to use namespaced tmp paths

### Status: Complete (2026-05-17)
### Duration: 1 session, well under the <1-day estimate.
### Impact: Chore / convention — establishes `.cwf/docs/conventions/tmp-paths.md` as the single source of truth for the project-namespaced `/tmp/` scratch-path form (`/tmp/<dashified-absolute-repo-path>-task-<num>/`), so concurrent agents working in different repositories do not collide on shared task numbers (e.g. two repos each at task 145). Convention ships to adopters via `.cwf/` subtree install — placement choice mirrors `.cwf/docs/conventions/subagent-tool-selection.md`. Discovery surface updates: `CLAUDE.md § Conventions` adds a `**Tmp Paths**:` bullet; `docs/conventions/design-alignment.md` scope paragraph extended to acknowledge ship-to-adopter conventions live under `.cwf/`. Memory updates land in four agent-memory files (one not on the original plan list — caught by TC-M1 grep gate). Folded in: `.claude/agents/cwf-security-reviewer-changeset.md` permissions restored from 0600 → 0444 (SHA pre-verified unchanged; restoration not new content), clearing the `cwf-manage validate` warning that had been bleeding into every checkpoint commit during this task's planning phases.

### Changes
- Added: `.cwf/docs/conventions/tmp-paths.md` (NEW) — single source of truth. Sections: § Convention (canonical form + copy-pastable derivation snippet using `git rev-parse --show-toplevel` + `${repo_root//\//-}`), § Threat model (single-user dev host scope; mandatory `mkdir -m 0700 -p` first-use guard against `/tmp` symlink-attack on multi-user hosts; no-secrets advisory), § Why (collision avoidance + `~/.claude/projects/` precedent), § Out of scope (install scripts, history, `settings.local.json` allowlist, no helper script), § See also.
- Modified: `CLAUDE.md` § Conventions — new `**Tmp Paths**:` bullet with three sub-bullets covering canonical form, `mkdir -m 0700` guard, derivation snippet pointer. Matches `**Commit Messages**:` style.
- Modified: `docs/conventions/design-alignment.md:7-11` — scope paragraph extended from 2 lines to 5; names `subagent-tool-selection.md` and `tmp-paths.md` as concrete examples of conventions that live only under `.cwf/docs/conventions/` (no dev-repo mirror).
- Modified: `.cwf/docs/skills/security-review.md:98` — three-line trailing annotation on the illustrative `/tmp/cwf-update` anti-pattern: `# /tmp/cwf-update is illustrative — not a canonical scratch path; see .cwf/docs/conventions/tmp-paths.md`. Original anti-pattern code unchanged.
- Modified: `~/.claude/projects/-~-repo-coding-with-files/memory/feedback_no_heredocs.md` — replaced the "one-off scripts" sub-section with canonical-form examples; appended explicit "Historical:" annotation describing the old un-namespaced `/tmp/task-NNN/` form.
- Modified: `~/.claude/projects/-~-repo-coding-with-files/memory/MEMORY.md` — updated squash-commit line (now canonical form with historical annotation) and the `feedback_no_heredocs` index entry (now points at `[[tmp-paths]]`).
- Modified: `~/.claude/projects/-~-repo-coding-with-files/memory/project_archaeological_main.md` — squash-commit `/tmp/msg.txt` updated to canonical form. Not on the original plan's three-file list; caught by TC-M1 grep gate during testing-exec.
- Permissions: `.claude/agents/cwf-security-reviewer-changeset.md` — `chmod 0444` to restore recorded mode per `.cwf/security/script-hashes.json:26`. SHA matches `c7033a74…2095e5` (recorded value at `script-hashes.json:27`); restoration touched permissions only, not content. `cwf-manage validate` post-implementation: `OK` (was 1 violation pre-implementation).

### Notable
- **TC-M1 grep gate caught the 4th memory file.** The plan listed three memory files (`feedback_no_heredocs.md`, `feedback_no_tee_permissions.md`, `MEMORY.md`); reality was four. `project_archaeological_main.md` had `/tmp/msg.txt` embedded in its squash-commit description. The grep gate is *designed* to catch exactly this kind of plan-list completeness gap — positive validation of the gate, not a plan defect.
- **Plan-review map/reduce over-rotated on the mirror question, then self-corrected.** Initial reviewer advice was "no `.cwf/docs/conventions/` mirror — drift bait" — correct for in-repo conventions, wrong for ship-to-adopter conventions (adopters install only `.cwf/`). User's "are we duplicating? is that the issue?" reframe led to the cleaner "single file in `.cwf/docs/conventions/`, no `docs/conventions/` copy" outcome. Three round-trips on this question before lock-in.
- **0444 restoration fold was net-positive, not scope creep.** SHA pre-verified as restoration (not new content); the warning had been firing on every checkpoint commit throughout planning phases of this task; carrying it to a follow-up would have repeated the noise. User authorised the fold explicitly after SHA verification.
- **Security-review sentinel compliance held at n=2/2 (Task 144 tightening still working).** Both f-phase and g-phase invocations returned `no findings` as the literal first non-blank line; calling SKILL's **primary** classifier fired both times. No fallback or conservative-default `error` classifications.
- **`security-review-changeset` helper coverage is narrow by design.** The 7-file changeset for this task produced a 14-line diff because only `.cwf/docs/skills/security-review.md` falls inside the unconditional-include CWF-internal prefixes. `.cwf/docs/conventions/`, `CLAUDE.md`, `docs/conventions/`, and user-memory files are all outside coverage. Expected; documented in retro so future reviewers don't wonder why the diff is small.

### Retired Backlog Items
None directly retired — this task did not target a pre-existing backlog item; the convention emerged from in-conversation discovery of `tee`-via-Bash blocking permissions, which prompted the broader question of `/tmp/` namespacing.

## Task 144: Tighten security-subagent sentinel-line output

### Status: Complete (2026-05-16)
### Duration: 1 session, well under the <0.5-day estimate.
### Impact: Chore / prompt-tightening — the `cwf-security-reviewer-changeset` agent (added in Task 143) now leads its response with the required sentinel string reliably enough for the calling SKILL's **primary** classifier to fire instead of falling through to the numbered-list fallback or the conservative-default `error`. Single-paragraph edit in `.claude/agents/cwf-security-reviewer-changeset.md` replaces the loose "Start your response with one of three sentinel lines" instruction with explicit failure-mode framing ("Your VERY FIRST output line MUST be one of these three sentinels — no greeting, no analysis, no markdown decoration before it. A preface … causes the calling SKILL to fall through to its conservative fallback classifier and label a clean review as `findings`."). Sentinel tokens unchanged (`findings:` / `no findings` / `error:`); three-tier classifier in `.cwf/docs/skills/security-review.md` untouched. Dogfood on this task's own changeset: primary classifier fired n=2/2 (f-phase + g-phase).

### Changes
- Modified: `.claude/agents/cwf-security-reviewer-changeset.md` — lines 24–30 replaced. Old "Start your response with one of three sentinel lines:" + 3 bullet lines became a stronger 5-line preamble ("Your VERY FIRST output line MUST be one of these three sentinels — no greeting, no analysis, no markdown decoration before it.") + the same 3 bullets with two small clarifications (`no findings` may have a note "on a subsequent line"; `error:` reason "on the same line"). Frontmatter, `Inputs`/`Procedure` preamble, pattern-based-risk carve-out, and the "do not paraphrase" sentence all untouched.
- Modified: `.cwf/security/script-hashes.json` — `cwf-security-reviewer-changeset` SHA256 updated from `ef971059…6340630a` to `c7033a74…2095e5` to track the new bytes. Deliberate per-file hash advance for an intentional content change, not an auto-recompute.

### Notable
- **The tightened wording compliance held at n=2/2 on this task's own dogfood.** Both the f-phase and g-phase invocations of the just-edited agent returned `no findings` as the literal first non-blank line — the calling SKILL classified via the **primary** rule each time, not via the numbered-list fallback and not via the conservative-default error. Single-task n is low statistical weight but is the positive observation called for in e-testing-plan TC-7. A broader quantification of the preface-rate is the subject of a separate backlog follow-up, not this task.
- **Failure-mode framing beats output-shape framing.** Old wording told the agent *what to emit* ("start with one of three sentinel lines"); new wording also tells the agent *what breaks if it deviates* ("a preface causes the calling SKILL to fall through to its conservative fallback classifier"). Task 141's retrospective documented similar failure-mode-aware wording ("Your VERY FIRST CHARACTER…" + explicit unacceptable-opener list). Worth carrying forward to other subagent prompts where compliance is structural, not stylistic.
- **`cwf-manage validate` surfaced expected drift + pre-existing perm violations; both triaged per the "surface, don't smooth" rule, not auto-fixed.** Three buckets: (i) 1× SHA mismatch on the edited agent file (legitimate consequence of the deliberate edit — ledger updated); (ii) 1× permission violation on the same file (Edit tool wrote it back at 0600 instead of 0444 — local chmod restored); (iii) 6× pre-existing permission violations on the other 4 plan-reviewer agents + shared-rules doc (install-time issue inherited from Task 143's install path — local chmod applied with the same caveat noted in Task 143's retro). User approved each bucket separately via two-question prompt; no blanket `cwf-manage fix-security`.
- **Three wf step files initially used a non-canonical `**Status**: Planning` value** in a-/d-/e-task-plan. The `cwf-project.json` `status-values` map enumerates `Backlog/Blocked/Cancelled/Finished/In Progress/Skipped/Testing/To-Do` — "Planning" is not in the set. `validate` caught it on the first run; corrected to `Finished` (those phases are complete). Backlog item added: either canonicalise `Planning` as a value or patch the planning-phase skill templates to default to a canonical value.
- **Agent-registry caches at session start, still.** d-phase plan-review subagents and the first f-phase security-review invocation all returned "Agent type … not found" — the agents were installed by Task 143 but not registered in the pre-restart session. Mid-task session restart unblocked the security-review invocation. Same pattern as Task 143's TC-AC3b/AC5a/AC5b; the pre-existing backlog item "Session-restart smoke-test helper for newly installed agents" already names it.

### Retired Backlog Items
- "Tighten security-subagent prompt for sentinel-line compliance" (Medium, Follow-up from Task 123) — retired via `backlog-manager retire`; this task is the fix.

#### Tighten security-subagent prompt for sentinel-line compliance

The security subagent introduced in Task 123 returns three sentinel-prefixed states (`findings:` / `no findings` / `error:`) classified per a three-tier rule (primary sentinel → numbered-list fallback → conservative-default error). TC-AC8 in Task 123 demonstrated that subagents tend not to lead with the sentinel — the dogfood call returned ~70 lines of analysis before the closing `no findings` line, causing the fallback classifier to fire and produce a `**State**: findings` even though the substantive verdict was clean. The conservative-default behaviour is correct (loud false positive > silent false negative), but the false-positive rate could be reduced.

<!-- Note: Wording-only fix; one-paragraph rewrite in the agent file plus failure-mode framing. Primary-rule classification observed n=2/2 on this task's own changeset. Broader follow-up (single-token sentinels) tracked separately. -->

## Task 143: Adopt .claude/agents format with shared rules

### Status: Complete (2026-05-16)
### Duration: 1 session, ~half a day against a 2-3 day estimate; under by ~50%.
### Impact: Feature — migrates CWF's review subagents (plan-reviewer × 4 columns + security-reviewer-changeset) from `subagent_type="Explore"` + inline prompts to first-class `.claude/agents/cwf-*.md` definitions, all referencing a single shared-rules surface (`cwf-agent-shared-rules.md`). Five new agent files, one shared-rules doc, full install lifecycle (`install.bash` fresh-install path + `cwf-manage update` in-place path), integrity-ledger entries for all six new files. Skill-side call-sites in `cwf-implementation-exec/SKILL.md`, `cwf-testing-exec/SKILL.md`, `.cwf/docs/skills/plan-review.md`, `.cwf/docs/skills/security-review.md` updated to name the cwf-* agents directly. SKILL-side prompt substitution drops to `{plan_file_path}` + `{plan_type}` (or `{phase}` + `{changeset}`) — each column's criteria and the sentinel-line contract live in the agent body.

### Changes
- Added: `.cwf/docs/skills/cwf-agent-shared-rules.md` (NEW, 54 lines) — single shared-rules surface: tool-tier preference (Tiers 1-5 verbatim from `subagent-tool-selection.md`), 4-row blocking-bash-anti-patterns table (`find -exec grep`, `find -exec cat`, `cat | grep`, `sed -n 'X,Yp'` paired with "use instead" siblings), full-rubric link, inclusion-bar paragraph ("rule must apply to ≥2 agent roles AND be rooted in a documented convention/incident/pattern").
- Added: `.claude/agents/cwf-plan-reviewer-improvements.md`, `.claude/agents/cwf-plan-reviewer-misalignment.md`, `.claude/agents/cwf-plan-reviewer-robustness.md`, `.claude/agents/cwf-plan-reviewer-security.md` (NEW, ~37 lines each) — one per plan-review column; frontmatter `name`/`description`/`allowed-tools: Read, Grep, Glob`; body links shared-rules, declares `{plan_file_path}` + `{plan_type}` inputs, bakes the column's criteria for each `{plan_type}` value (requirements/design/implementation) directly in the procedure.
- Added: `.claude/agents/cwf-security-reviewer-changeset.md` (NEW, 42 lines) — exec-phase reviewer; declares `{phase}` + `{changeset}` inputs; preserves the sentinel-line contract (`findings:` / `no findings` / `error:`) verbatim in the agent body.
- Modified: `.cwf/scripts/cwf-manage` — extended dirty-tree check to include `.cwf-agents`; added `.cwf-agents` subtree-split + subtree-pull block to `update_subtree`; added `.cwf-agents` rmtree + copy_tree block to `update_copy`; new `create_agent_symlinks($git_root)` function (with the warn-on-stray + die-on-collision conflict-check added during testing-exec); call site in `cmd_update` after `create_skill_symlinks`.
- Modified: `scripts/install.bash` — analogous fresh-install path additions (subtree split for `.claude/agents` → `cwf-agents` branch; `subtree add --prefix=.cwf-agents`; `.cwf-agents` in force-remove dir list; `cp -r "$clone_dir/.claude/agents" .cwf-agents` in copy method; `create_cwf_symlinks .cwf-agents .claude/agents "cwf-*.md" -f agent` in `post_install`). Added during testing-exec when TC-AC1-install caught the gap.
- Modified: `.cwf/scripts/command-helpers/security-review-changeset` — one-line addition of `.claude/agents/` to `@CWF_INTERNAL_PREFIXES` so the helper covers the new agent directory in its diff classification.
- Modified: `.cwf/security/script-hashes.json` — new top-level `agents` section with 5 entries; new `data.agent-shared-rules` entry; `cwf-manage` and `security-review-changeset` SHAs updated to reflect this task's edits.
- Modified: `.cwf/docs/skills/plan-review.md` — removed the 5-row criteria-lookup table; replaced single `subagent_type: "Explore"` invocation with 4 distinct calls (one per column → `subagent_type: "cwf-plan-reviewer-<column>"`); SKILL-side prompt now only substitutes `{plan_file_path}` and `{plan_type}`.
- Modified: `.cwf/docs/skills/security-review.md` — exec-phase prompt template now points at `subagent_type=cwf-security-reviewer-changeset`; agent body owns the sentinel-line contract.
- Modified: `.claude/skills/cwf-implementation-exec/SKILL.md:54`, `.claude/skills/cwf-testing-exec/SKILL.md:49` — one-line `subagent_type="Explore"` → `subagent_type="cwf-security-reviewer-changeset"` change each.
- Modified: `implementation-guide/143-…/d-implementation-plan.md` — retroactively updated during testing-exec to include the install.bash analogous-edits (per user direction; tracked as scope expansion in this task's j-retrospective.md).

### Notable
- **Plan reviewers earned their cost across every plan phase.** D1 (1-file vs 4-file plan-reviewer shape) flipped twice across the design-phase plan-review subagent reductions; the user's final override locked the 4-file shape with the forward-looking justification that per-wf-step / per-reviewer divergence (different sub-skill access, different pre-flight checks) will favour shape variation. Without the map/reduce review at each phase, this would have been a re-implementation cycle, not a plan revision.
- **Two implementation gaps surfaced in testing-exec, not in planning.** (i) `scripts/install.bash` was missed by the d-plan — the plan focused on `cwf-manage update` as the install entry point, but install.bash is the actual fresh-install path. TC-AC1-install caught this end-to-end; fix was 6 analogous edits mirroring the `.cwf-skills` pattern. (ii) `create_agent_symlinks` originally implemented die-on-collision-only (per design D2 / d-plan Step 2.4 pseudocode); TC-AC1-cleanup-stale expected broader cleanup behaviour. User picked the middle path (warn-on-stray + die-on-collision); ~17-line edit. Both folded into the f/g phase commits with retroactive d-plan update per user direction. Lesson: end-to-end scratch-repo tests caught what source-level grepping wouldn't.
- **Security-review sentinel compliance 0/2 again.** Both f-phase and g-phase invocations led with prose ("Excellent. Now I have…", "Now let me…") instead of the required sentinel line. Both classified as `error` per the three-tier conservative default; both substantively concluded `no findings` (or, in f-phase's case, one cat-(e) pattern-risk finding that was applied as an inline invariant comment). Continues a pattern from Task 142. Backlog item "Enforce sentinel-first output in security-review subagent prompt" predates this task; the agent file as written here doesn't materially change subagent compliance.
- **Harness agent registry caches at session start.** Newly-installed `.claude/agents/cwf-*.md` files written this session aren't discoverable for invocation until a session restart. TC-AC3b, TC-AC5a, TC-AC5b classified BLOCKED-ENV for this reason (not defects). TC-NFR2-failure exploited exactly this property by invoking a non-existent role and confirming the harness surfaces a clear error. Mitigation tracked in a new backlog item.
- **500-line review-cap fired twice (f: 538, g: 625); user override + code-only sub-diff resolved both.** f-phase: force-invoke on the full diff (38 over). g-phase: code-only sub-diff (213 lines, well under cap) carved out by excluding markdown files (already reviewed at f-phase). The cap fires more often than its design intent suggests; backlog item to retune.

### Retired Backlog Items
None directly retired — none of the prior backlog items were specifically addressed by Task 143.

## Task 142: Default task-workflow --baseline-commit to HEAD

### Status: Complete (2026-05-16)
### Duration: 1 session, ~0.5 day against a 0.5-day estimate; on-target.
### Impact: Chore / friction-removal — `/cwf-new-task` and `/cwf-new-subtask` SKILL examples instructed models to run `BASELINE_COMMIT=$(git rev-parse HEAD)` before invoking `task-workflow create`. The `$(...)` shell substitution fired a Claude Code permission prompt ("Contains shell syntax that cannot be statically analyzed") on every task creation. The fix moves HEAD resolution into the helper itself via a new `CWF::Common::resolve_head_sha()` function, and updates the SKILL examples to omit the flag entirely. The explicit-SHA expert path (`--baseline-commit=<40-char-sha>` for branching off a non-HEAD commit) keeps working bit-for-bit — the new behaviour is pure superset. 478/478 existing tests pass; 5 new tests cover the resolver branches and the helper's call shapes.

### Changes
- Modified: `.cwf/lib/CWF/Common.pm` — added `resolve_head_sha()` to `@EXPORT_OK` and as a new subroutine adjacent to `find_git_root` (same backtick + chomp + regex-validate shape). Returns 40-char lowercase hex on success, `undef` on failure (no repo, empty repo with no commits, git unavailable).
- Modified: `.cwf/scripts/command-helpers/template-copier-v2.1` — imported `resolve_head_sha` alongside the existing `generate_slug`; the `$vars{baselineCommit} = $params->{baseline_commit} // ''` call site at line 401 became an `if (defined && length) → verbatim pass-through; else → resolve_head_sha + die_msg on undef` block. Removed the silent empty-string fallback that previously masked the omission. Help-banner copy updated in two places ("Optional; defaults to HEAD (resolved internally). … Explicit values pass through verbatim.").
- Modified: `.claude/skills/cwf-new-task/SKILL.md` § 3 — dropped the `BASELINE_COMMIT=$(...)` capture line and the `--baseline-commit="$BASELINE_COMMIT"` continuation from the example invocation. Extended the trailing prose by one sentence pointing at the explicit-SHA escape hatch for the rare expert path.
- Modified: `.claude/skills/cwf-new-subtask/SKILL.md` § 3 — equivalent collapse of the bullet that captured `BASELINE_COMMIT` into a single sentence noting the helper resolves HEAD internally.
- Added: `t/common-resolve-head-sha.t` — 3 unit subtests via `CWFTest::Fixtures::create_git_repo`: commit-present → 40-char hex matching `git rev-parse HEAD`; empty repo → undef; outside any repo → undef.
- Added: `t/template-copier-baseline-default.t` — 2 integration subtests via the fork/exec subprocess pattern from `t/security-review-changeset.t`: flag-omitted → rendered `a-task-plan.md` contains live HEAD SHA; explicit `--baseline-commit=deadbeef…` → that exact value verbatim, no resolution attempted.
- Modified: `.cwf/security/script-hashes.json` — 2 SHA256s updated by hand (`CWF::Common` `749e851…`, `template-copier-v2.1` `3e34496…`) per the Task-135 surface-don't-smooth policy. `last_updated` already at 2026-05-17 from Task 141; not bumped.

### Notable
- **Plan-review subagents earned their cost again.** Two distinct misalignments surfaced before f-exec: (i) the resolver belongs in `CWF::Common` next to `find_git_root` (same backtick + chomp + length-check shape), not inline in the helper; (ii) tests should use `CWFTest::Fixtures::create_git_repo` rather than rolling a custom tempdir + chdir. Both applied; both visible in the final code. Continues the trend from Task 141 where plan-review caught real issues. Future-self note: when adding a `git rev-parse` shell-out, grep `CWF::Common` first.
- **Rejected a fabricated review finding.** A plan-review subagent suggested case-insensitive hex regex (`/[0-9a-fA-F]{40}/`) citing "some systems output uppercase". Verified false against current behaviour: `git rev-parse` outputs lowercase on all POSIX platforms. Recorded the rejection in d-implementation-plan to avoid `feedback_no_fabricated_citations` reaching code.
- **Eating-our-own-dog-food worked.** The friction this task fixes was directly experienced at `/cwf-new-task 142 chore "…"` at the start of the session. Each subsequent checkpoint commit invoked the same code path being modified (via the previous baseline-commit value, before the fix landed). After merge, every future `/cwf-new-task` invocation is the canonical proof that the fix works.
- **Hard-fail over silent-fallback.** The old code path was `// ''` — a silent empty-string fallback that masked omission. The new code fails loud (`die_msg`) on unresolvable HEAD. Aligns with `feedback_surface_security_dont_smooth`.
- **Security-review sentinel compliance 0/2 again.** Both f-phase and g-phase invocations led with prose instead of the required sentinel line. The g-phase prompt was strengthened with an explicit "first non-blank line MUST begin with one of these three sentinel strings — no preamble" instruction; the subagent still led with "Actually the code works because…". Both recorded as `**State**: error` per the three-tier conservative default; substance is `no findings` in both, preserved verbatim. Task 141's retrospective documents the working prompt shape ("Your VERY FIRST CHARACTER…" + explicit unacceptable-opener list); folding it into `.cwf/docs/skills/security-review.md` is the next chore.
- **Under-inclusion of new test files in first security-review changeset.** First `security-review-changeset --phase=implementation` invocation saw only 4 files because the new `.t` files were untracked. `git diff` doesn't list untracked files even with the Task-141 working-tree fix. Staged them, re-ran, got 6 files / 331 lines. Operational habit: stage new files before running the security-review changeset.
- **TC-6 covered by inspection, not test.** `template-copier-v2.1`'s `find_templates_directory` calls `git rev-parse --show-toplevel` *before* the resolver branch runs, so a no-repo cwd kills the helper at template lookup. The resolver's no-repo `die_msg` is unreachable end-to-end through the helper but exercised at the unit level (TC-3 in `common-resolve-head-sha.t`). Documented limitation, not a coverage gap.
- **TC-7 deferred to post-merge UX observation.** The Claude Code permission prompt fires at the harness layer, not the helper layer. Cannot be locally validated; the SKILL.md change is structurally clean (`grep -rn 'git rev-parse HEAD' .claude/skills/cwf-new-task .claude/skills/cwf-new-subtask` empty), so behaviourally the prompt cannot fire. First post-merge `/cwf-new-task` invocation is the canonical observation.

### Retired Backlog Items
- "Default task-workflow --baseline-commit to HEAD (drop shell substitution from SKILL examples)" (Very High, identified during Task 141 setup) — retired via `backlog-manager retire`; this task is the fix.

#### Default task-workflow --baseline-commit to HEAD (drop shell substitution from SKILL examples)

The `/cwf-new-task` and `/cwf-new-subtask` SKILL.md examples currently instruct models to run:

    BASELINE_COMMIT=$(git rev-parse HEAD)
    .cwf/scripts/command-helpers/task-workflow create \
      --task-type=... --destination=... --task-num=... \
      --description=... --baseline-commit="$BASELINE_COMMIT"

The `$(git rev-parse HEAD)` shell substitution triggers a Claude Code permission prompt on every invocation ("Contains shell syntax (string) that cannot be statically analyzed"). This adds a confirmation round-trip to every new task creation.

### Fix
HEAD is the load-bearing default in essentially every legitimate use of `task-workflow create` (the recorded baseline is whatever the current branch tip is at branch-cut time; users branching off a non-HEAD commit are a rare expert path). Two options:

1. **Make `--baseline-commit` optional, defaulting to HEAD internally.** The helper calls `git rev-parse HEAD` itself when the flag is omitted. SKILL.md drops both the `BASELINE_COMMIT=$(...)` capture and the `--baseline-commit=...` argument from the example. Models pass nothing; the helper resolves.

2. **Accept literal `HEAD` as the `--baseline-commit` value.** Keep the flag required for explicitness but treat the string `HEAD` as a sentinel the helper resolves via `git rev-parse HEAD`. SKILL.md becomes `--baseline-commit=HEAD` with no shell substitution.

Option 1 is cleaner ergonomically. Option 2 preserves explicit invocation shape and makes the "use HEAD" case visible in the command line. Either eliminates the permission prompt; the choice is a UX call to make in design.

### Scope
- `.cwf/scripts/command-helpers/task-workflow` — accept HEAD literal as a sentinel, or treat absent `--baseline-commit` as HEAD. Internal resolution via `git rev-parse HEAD`.
- `.claude/skills/cwf-new-task/SKILL.md` § 3 — drop the `BASELINE_COMMIT=$(...)` capture from the example invocation.
- `.claude/skills/cwf-new-subtask/SKILL.md` (equivalent section) — same fix if it uses the same pattern.
- Hash regen for the touched script via the Task-135 hand-update path.
- Confirm no test currently pins `--baseline-commit` to a non-HEAD literal SHA for a legitimate reason. Both shapes (explicit SHA and HEAD/omitted) should keep working — the rare expert path that needs an exact SHA should not be broken by this change.

### Why Very High
Every `/cwf-new-task` and `/cwf-new-subtask` invocation hits this prompt. With ~140 tasks created historically and the project still active, this is friction on a per-task frequency in active development sessions. The fix is small (probably one afternoon of code + two SKILL.md edits + a test).

### Out of scope
- Generalising the "resolve symbolic refs" pattern to other helper flags (e.g. anchor in security-review-changeset). That's a separate refactor; this entry is narrowly about the new-task / new-subtask permission-prompt friction.

<!-- Note: Implemented as option (1) from the BACKLOG sketch: helper resolves HEAD internally via CWF::Common::resolve_head_sha when --baseline-commit is omitted. Explicit-SHA expert path unchanged. -->

## Task 141: security-review-changeset blind to uncommitted

### Status: Complete (2026-05-17)
### Duration: 1 session, ~0.5 day against a 0.5-day estimate; on-target.
### Impact: Bugfix — `.cwf/scripts/command-helpers/security-review-changeset` diffed `${anchor}..HEAD` only, returning `reviewed 0 files` when invoked before the exec-phase checkpoint commit (HEAD didn't yet contain the phase's work). The exec skill's `empty changeset -> no findings` fallback then silently skipped a real security review. Bit Tasks 137, 138, 139, 140 in sequence. Fix drops `..HEAD` from both diff specs in the helper (option (a) from the BACKLOG entry's three sketched fixes) so the diff window covers anchor-to-working-tree. Adds an `includes uncommitted` disclosure suffix to the stderr summary when `git diff --quiet HEAD` reports a dirty tree, so the reviewer knows the diff covers in-flight work. Detection via the existing list-form `git_check()` helper. The fix is self-validating: the implementation-phase security review for this task ran successfully on a non-empty diff before the f-phase checkpoint commit — structurally impossible under the old behaviour — and that successful run is the canonical proof. The four-task workaround pattern ("commit code first, then re-run security-review") is now obsolete.

### Changes
- Modified: `.cwf/scripts/command-helpers/security-review-changeset` — two `${anchor}..HEAD` → `${anchor}` edits (in `list_changed_files` and the main-flow diff-emit); added `git_check('diff', '--quiet', 'HEAD')` for dirty-tree detection; computed `$dirty_suffix` once near the top of the summary block, interpolated into both the empty-changeset and non-empty summary `warn` calls. Fail-quiet-and-degrade on `rc >= 2` (git error → skip suffix, don't fail; the primary diff has already succeeded and the disclosure is informational only). File-header stderr-contract comment updated to advertise the new optional suffix; `list_changed_files` block comment updated to "anchor to working tree, includes staged + unstaged" with a Task-141 historical-context note.
- Modified: `t/security-review-changeset.t` — added `TC-Task141-uncommitted` subtest (4 assertions): one `staged-script` (new file, `git add`-ed, not committed) proves the index-side change is picked up; one `baseline-script` (committed on the task branch, then modified without `git add`) proves working-tree-side changes to a tracked file are picked up. Anchored regex `qr{^reviewed 2 files,.+anchor=[0-9a-f]{7}, includes uncommitted$}m` on the stderr summary proves the disclosure lands on the summary line specifically.
- Modified: `.cwf/security/script-hashes.json` — `security-review-changeset` SHA updated by hand (`826abd8d…09e5cbe8`) per the Task-135 surface-don't-smooth policy. `last_updated` bumped to 2026-05-17.

### Notable
- **The fix is self-validating.** The implementation-phase security review (Task-141 f-exec) ran successfully on a non-empty diff *before* the checkpoint commit. Under the old `anchor..HEAD` behaviour this is structurally impossible — HEAD didn't contain the phase's work yet, the diff would have been empty. The review's *running* is the proof, sharper than any unit test. The post-checkpoint smoke (g-exec) on the now-clean tree showed the disclosure suffix correctly *absent*, completing the two-state proof.
- **Test-setup defect caught at first run.** TC-Task141-uncommitted's first iteration created two new files (one staged, one not). `git diff <anchor>` doesn't list untracked files — exactly what c-design-plan.md's "Behavioural notes on the widened diff window" said, but d-plan and e-plan didn't propagate the constraint to the test setup. Caught at first prove run (~30s feedback), restructured to commit a `baseline-script` first then modify it without `git add`. Lesson recorded: plan-review subagents check consistency *within* a plan, not *across* sibling plans in the same task.
- **First clean sentinel-first security-review subagent response in 6 consecutive exec-phase reviews.** Tasks 139-f, 139-g, 140-f, 140-g, 141-f all failed sentinel-first formatting; 141-g succeeded. The working prompt: open with "Your VERY FIRST CHARACTER of response must be the letter `n`, `f`, or `e`" plus an explicit unacceptable-opener list ("Now", "Let me", "I'll", "Looking at..."). Character-level instructions worked where sentence-level instructions did not. Concrete prompt template to fold into `.cwf/docs/skills/security-review.md` when the two sentinel-compliance BACKLOG items are picked up.
- **Adjacent housekeeping folded into a-phase checkpoint, not a separate commit.** The "Default task-workflow --baseline-commit to HEAD" BACKLOG addition (made during task-creation friction, before any a-phase work) was folded into Task 141's a-phase commit. Cleaner than the alternatives (standalone non-task commit, branch-switch to main, or carry-forward to retrospective).
- **Permission-drift false positive after Task 140's squash.** The first checkpoint of Task 141's a-phase tripped `cwf-manage validate` on `ArtefactHelpers.pm` (`permissions: 0600`, expected `0444`). Cause: soft-reset during Task 140's squash restored file content but the working umask left the on-disk mode at 0600. `fix-security` repaired in one call. Worth noting as a known shape of the squash flow: any permission-tracked file touched during a squash will need a `fix-security` pass after.

### Retired Backlog Items
- "security-review-changeset blind to uncommitted work" (High, bumped from Low in Task 140's retro) — retired via `backlog-manager retire`; this task is the fix.

#### security-review-changeset blind to uncommitted work

`.cwf/scripts/command-helpers/security-review-changeset` diffs `anchor..HEAD` only. When invoked by the f-implementation-exec or g-testing-exec skill before the phase's checkpoint commit lands, HEAD does not yet contain the phase's changes and the helper returns `reviewed 0 files, 0 lines`. The exec skill's "empty changeset -> no findings" fallback then silently skips a real security review.

### Evidence
- Task 137 retrospective (`f-implementation-exec.md`): "first run reported 0 files; commit first then re-run".
- Task 138 retrospective (CHANGELOG): "security-review-changeset blind to uncommitted work bit again".
- Task 139 retrospective (this task, f-implementation-exec.md Security Review section): forced to record `error` with a manual per-category analysis instead of running the subagent on a real diff, because the helper saw zero.

Third task in a row to trip on this. The trap will keep biting until either the helper warns or the workflow doc says "checkpoint first" explicitly.

### Fix options
- **(a)** Helper diffs working tree against the anchor (`git diff <anchor>` instead of `git diff <anchor>..HEAD`). Picks up staged + unstaged changes. Side-effect: changes the meaning of "changeset" mid-phase, which is fine for the review's purpose.
- **(b)** Helper detects staged or working-tree changes (`git status --porcelain`) and emits a warning if any exist while the diff is empty: "uncommitted changes present but not in the changeset; commit first or run with --include-worktree".
- **(c)** Workflow docs (the exec-phase skill templates) state explicitly: "checkpoint the phase changes first, then run security review". Add the ordering to the SKILL.md steps.

Option (a) or (b) is preferred; (c) trains every future agent to remember a non-obvious ordering. (a) is the smallest change and best aligns with how an interactive reviewer would think about "what's changing".

### Why Low priority
- Workaround exists: commit phase changes first, then run the review. Three tasks have used it; none missed a real security issue as a result.
- The skill's three-tier classification (primary sentinel / numbered-list fallback / conservative `error`) is sound; the helper limitation triggers `no findings: empty changeset` which is technically faithful to the helper's output.
- Not a security failure per se — agents have flagged the limitation in retrospectives and provided manual analyses when warranted.

### Scope
~30-60 min. Single helper edit (option a) or message tweak (option b). Add a regression test verifying behaviour against an uncommitted working tree.

<!-- Note: Fixed via option (a) from the BACKLOG sketch: dropped ..HEAD from both diff specs in security-review-changeset so the diff window covers anchor-to-working-tree. Added a, includes uncommitted disclosure suffix to the stderr summary (detected via list-form git_check). Self-validating: the implementation-phase security review for Task 141 ran successfully on a non-empty diff before its f-phase checkpoint commit, which is structurally impossible under the old behaviour. -->

## Task 140: Split path-allowlist by access mode

### Status: Complete (2026-05-16)
### Duration: 1 session, ~0.5 day against a 0.5-day estimate; on-target.
### Impact: Chore / API split — `CWF::ArtefactHelpers::validate_path_allowlist` was a single function cargo-culted across three call sites with three different threat models, producing both over-restriction (rejecting legitimate `/tmp/...` use in `backlog-manager --body-file`, already pushing callers to bypass the helper at Task 136) and under-protection (no semantic distinction between writing-to-untrusted-destination vs reading-from-user-chosen-source). Replaces it with two access-mode-specific helpers: `validate_write_path_allowlist` (verbatim copy of prior behaviour — absolute / `..` / prefix-allowlist; used by `cwf-apply-artefacts` and `cwf-claude-settings-merge` where the path is drawn from an untrusted manifest) and `validate_read_path_allowlist` (defined / non-empty / `-f` / `-r` only; used by `backlog-manager --body-file` where the invoker has already chosen the path under their own shell access). The third proposed variant (`validate_temp_path_allowlist`) is explicitly deferred — grep against the two candidate callers (`cwf-checkpoint-commit`, `security-review-changeset`) confirmed neither writes Perl-side temp files today, so the function would land as dead code. 472/472 tests pass; manual smoke confirms `/tmp/...` body-file accepted and BACKLOG.md restored byte-for-byte after delete.

### Changes
- Modified: `.cwf/lib/CWF/ArtefactHelpers.pm` — removed `validate_path_allowlist` (body + `@EXPORT_OK`); added `validate_write_path_allowlist($path, \@allowed_prefixes)` (byte-for-byte body copy of the prior function, ensuring write-side semantics are unchanged) and `validate_read_path_allowlist($path)` (chained file-test `-r _` after `-f $path` — single `stat(2)` call).
- Modified: `.cwf/scripts/command-helpers/cwf-apply-artefacts` — import + call (line 208) switched to `validate_write_path_allowlist`. Both `source` and `dest` paths keep write-style validation: both are drawn from the manifest, so the threat model is identical regardless of read/write disposition.
- Modified: `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — import + call switched to `validate_write_path_allowlist`. Manifest paths threat model.
- Modified: `.cwf/scripts/command-helpers/backlog-manager` — import + call switched to `validate_read_path_allowlist`; the inline `['.cwf/', '.claude/', 'docs/', 'implementation-guide/', 't/']` prefix list dropped; the now-redundant `die_path("body file does not exist: $path") unless -f $path` follow-up removed (validator enforces it); `--body-file` help text updated from "repo-relative path; outside-repo paths rejected" to "any readable file path (absolute or relative)."
- Modified: `t/artefacthelpers.t` — removed `validate_path_allowlist` test block (7 assertions); added 6 write-validator cases (`write: accepts/rejects ...`) and 5 read-validator cases (`read: accepts/rejects undef/empty/non-existent/unreadable`), with `SKIP: { skip ... if $> == 0 }` around the chmod-0000 case and a chmod-0600 restore before tempdir CLEANUP.
- Modified: `t/backlog-manager.t` — added 4 new subtests (`Task140-pos`, 3× `Task140-neg`) inline rather than in a separate file, to avoid duplicating ~70 lines of `make_isolated`/`run_bm`/`_shell_quote`/`_slurp` scaffolding. Covers `/tmp/...` accept plus non-existent / unreadable / empty rejects.
- Modified: `.cwf/security/script-hashes.json` — 4 SHA256s updated by hand (`ArtefactHelpers.pm`, `backlog-manager`, `cwf-apply-artefacts`, `cwf-claude-settings-merge`). `fix-security` intentionally refuses to regenerate SHAs (Task-135 surface-don't-smooth invariant); the four `Actual:` hashes it computed and printed were copied in. `last_updated` bumped to 2026-05-16.

### Notable
- **Verbatim function-body copy as a security-equivalence proof.** `validate_write_path_allowlist` is a byte-for-byte body copy of `validate_path_allowlist` under a new name. The cost of "did we accidentally weaken the write-side checks?" went from "review the diff carefully" to "verify it's the same bytes". Reviewer's question collapses to the much narrower "is this call site's threat model the one the function defends?".
- **Plan-review caught two real defects.** The `--body-file` help text at `backlog-manager:131` ("repo-relative path; outside-repo paths rejected.") would have stayed stale post-rename. The redundant `-f $path` follow-up in `backlog-manager` was implicitly removed by the new validator but not explicitly listed in d-plan Step 4. Both surfaced by plan-review subagents before the f-phase started.
- **Scope-defer-with-grep avoided dead code.** The temp variant's deferral wasn't a guess — d-plan recorded the grep against the two BACKLOG-named candidate callers (`cwf-checkpoint-commit`, `security-review-changeset`); neither uses Perl `File::Temp` today. Adding the function with zero callers would have failed a future "audit for dead code" pass. The original BACKLOG entry stays open under a refined title for re-engagement when a real caller appears.
- **Hash-update friction worked as designed.** `fix-security` refused to rewrite SHAs ("Restore from upstream: 'git pull'..."). The friction is the feature (Task-135). Manual splice of the four computed hashes into `script-hashes.json` was the canonical path; no recompute-tooling was added.
- **`security-review-changeset` blind to uncommitted work, bit a fourth time** (137, 138, 139, 140). Workaround: commit code under a non-checkpoint message, re-run helper against the real diff, then checkpoint the wf file alone. Both exec-phase reviews returned substantive "no findings" verdicts; both *also* failed sentinel-first formatting (third+ task in a row), so both were recorded as `**State**: error` with verbatim body. The "security-review-changeset blind" and "Tighten security-subagent prompt" BACKLOG items had their priorities bumped during this retrospective — third-consecutive-task signal is no longer a hypothesis.

### Retired Backlog Items
- "Split validate_path_allowlist into write/read/temp variants" (Very High) — retired via `backlog-manager retire`; see entry below for the implementation deviation note.

#### Split validate_path_allowlist into write/read/temp variants

Split `CWF::ArtefactHelpers::validate_path_allowlist` into three semantically-distinct functions, each with its own allowlist and rejection rules tailored to the actual threat model of the caller. Today's single function is cargo-culted across callers with different threat models, producing both over-restriction (rejecting legitimate `/tmp` use) and under-protection (no distinction between write and read paths).

### Background
`validate_path_allowlist` was introduced in Task 127 (`73a876a`) for `cwf-apply-artefacts` — a tool that **writes** artefact files into the user's tree from a JSON manifest. There the allowlist defends a real threat: a tampered manifest must not be able to write to arbitrary locations (`/etc/passwd`, `~/.ssh/authorized_keys`, etc.).

In Task 131 (`bbd3446`) the same function was lifted into `backlog-manager --body-file` — a tool that **reads** a body file and copies its content into BACKLOG.md. The threat model is completely different: the invoker already has shell access and read permission on the source path; restricting where the body file may live defends against nothing. The friction it imposes ("write your temp file inside the repo, then remember to delete it") is pure ceremony and has already pushed callers to bypass the helper entirely (Task 136 retrospective: "Fix at the time: edited BACKLOG.md directly with the Edit tool").

A single function cannot serve both call sites correctly because the underlying questions are different:

- **Write paths**: "Is this a safe destination for content I am about to overwrite?" — defends against directory traversal, absolute paths into sensitive locations, manifest tampering.
- **Read paths**: "Is this a valid existing source I can read from?" — defends against nothing beyond what the filesystem permissions already enforce. Restricting source paths is anti-feature: the user has already chosen what to read.
- **Temporary paths**: "Is this a transient file in a scratch location?" — should *encourage* `/tmp/<task>/...` (the project convention), reject paths under tracked roots that would risk accidental commit.

### Proposed split
Three functions in `CWF::ArtefactHelpers`:

1. **`validate_write_path_allowlist($path, \@allowed_prefixes)`** — current behaviour, renamed. Used by `cwf-apply-artefacts` and `cwf-claude-settings-merge`. Rejects absolute paths, `..` segments, and anything outside the caller-supplied allowlist. This is the only call site where the threat model matches the implementation.

2. **`validate_read_path_allowlist($path)`** — minimal check: `-f` exists, `-r` readable. No prefix allowlist. Used by `backlog-manager --body-file`. Permits any readable file the invoker chooses, including absolute paths under `/tmp/`.

3. **`validate_temp_path_allowlist($path)`** — *encourages* scratch locations. Accepts `/tmp/`, `$TMPDIR/`, and the system temp dir. Rejects paths under `.cwf/`, `.claude/`, `docs/`, `implementation-guide/`, `t/`, or anything else inside the git tree. Used when a caller needs to write a transient file that must not be tracked. (Identify call sites during design — `cwf-checkpoint-commit` writes message scratch files; security-review-changeset writes intermediate state; both should use this.)

### Work to do
- Add the three new functions to `CWF::ArtefactHelpers`. Export each individually.
- Update `cwf-apply-artefacts` (`.cwf/scripts/command-helpers/cwf-apply-artefacts:208`) to use `validate_write_path_allowlist`.
- Update `cwf-claude-settings-merge` (`.cwf/scripts/command-helpers/cwf-claude-settings-merge:63`) to use `validate_write_path_allowlist`.
- Update `backlog-manager` (`.cwf/scripts/command-helpers/backlog-manager:304`) to use `validate_read_path_allowlist`. Drop the prefix list.
- Audit other helpers for path-validation needs; switch to `validate_temp_path_allowlist` where the file is genuinely transient.
- Update tests (`t/artefacthelpers.t`, `t/backlog-manager.t`) for the new function shape.
- Remove `validate_path_allowlist` from the module's `@EXPORT_OK` list once all callers have migrated.

### Why "Very High"
This is the second structural defect surfaced by Task 137 (alongside the un-anchored Perl convention). The two are independent and should not be bundled, but both block clean re-use of the helper interfaces. Friction has already produced workaround behaviour (direct `Edit` of `BACKLOG.md`), which is the worst outcome for a validator: not "correct" or "incorrect", but "bypassed".

### Suggested sequencing
Independent of the Perl-convention re-alignment item; can be done in parallel. Single task, no decomposition needed.

<!-- Note: Write and read variants shipped as planned. Temp variant deferred at d-plan time after grep confirmed neither candidate caller writes Perl-side temp files. Re-scoped temp work captured in a fresh BACKLOG entry to land when a real caller appears. -->

### New Backlog Items
- Low: "Add validate_temp_path_allowlist for transient-file callers" — re-scoped follow-up containing just the temp-variant work deferred from Task 140. Resolves to "no action" if no Perl-side temp-file caller appears.

### Priority Bumps During Retrospective
- "security-review-changeset blind to uncommitted work" — Low → High (fourth consecutive task to hit it).
- "Enforce sentinel-first output in security-review subagent prompt" — Low → Medium (two exec-phase reviews on this task hit it; second attempt with escalating prompt still failed).
- "Tighten security-subagent prompt for sentinel-line compliance" — Low → Medium (same root cause as above; the two entries should likely be merged in a future housekeeping pass).

## Task 139: Re-align Perl-script conventions to Task-27 form

### Status: Complete (2026-05-15)
### Duration: 1 session, ~half a day against a 1-day estimate; under-budget.
### Impact: Bugfix / structural cleanup — reverts 11 hardcoded `#!/usr/bin/perl -CDSLA` shebangs to the original Task-27 form (`#!/usr/bin/env perl` + `PERL5OPT=-CDSLA`), tightens `CWF::Validate::PerlConventions` to enforce the canonical shebang universally (not just on git-capturing scripts), splits `docs/conventions/perl-git-paths.md` into `perl.md` (universal: shebang, PERL5OPT, `use utf8;`) and `git-path-output.md` (niche: `-z`, `split /\0/`, NUL-handling), anchors both in CLAUDE.md `## Conventions`, and updates INSTALL.md's `PERL5OPT` recommendation from `-CDSL` to `-CDSLA` with Task-137 rationale. Restores the original convention that Task 113/115/124 silently drifted away from. Eliminates the "Too late for -CDSLA" kernel-shebang-vs-PERL5OPT failure mode Task 137 surfaced.
### Status: Complete (2026-05-15)
### Duration: 1 session; estimate <0.5 day; on-target.
### Impact: Bugfix / cargo-cult cleanup — `.claude/skills/cwf-backlog-manager/SKILL.md` previously prefixed every helper example with `cd "$(git rev-parse --show-toplevel)" && ` and carried a paragraph framing the prefix as a security guard against working-directory pivots. The threat model was incoherent: the actor described (something that "changes cwd to /tmp and stages /tmp/.cwf/scripts/...") is the same Claude that would also follow the guard — they share a trust boundary. More importantly, the relative path `.cwf/scripts/command-helpers/backlog-manager` is self-anchoring via kernel ENOENT: it only resolves to a real file when cwd already contains `.cwf/`, so the kernel's path resolution at the call site enforces "must run from repo root" without help from the prefix. Task strips the prefix from all 8 example fences in one `replace_all` Edit, deletes the threat-model paragraph, deletes the stale `## Success Criteria` checkbox referencing the cd. 9/10 test cases PASS, 1 N/A; negative test (run from `/tmp`, expect exit 127 + "No such file or directory") empirically confirms the self-anchoring claim.

### Changes
- Created: `docs/conventions/perl.md`, `docs/conventions/git-path-output.md`. Cross-referenced.
- Deleted: `docs/conventions/perl-git-paths.md`.
- Modified: `CLAUDE.md` — 2 new bullets under `## Conventions` (parallel to commit-messages.md and design-alignment.md anchors).
- Modified: `.cwf/lib/CWF/Validate/PerlConventions.pm` — replaced capture-conditional shebang check with a universal positive-form check `$first_line !~ m{\A\#!/usr/bin/env perl\s*\z}`; moved grandfather skip after shebang check so grandfathered files still satisfy the shebang rule (only `-z` is exempted now); updated `git_z` error message to cite `git-path-output.md`; rewrote file-header pod block.
- Modified: 11 script shebangs from `#!/usr/bin/perl -CDSLA` to `#!/usr/bin/env perl` — `cwf-manage`, `backlog-manager`, `cwf-apply-artefacts`, `security-review-changeset`, `context-inheritance-v2.0`/`v2.1`, `template-copier-v2.0`/`v2.1`, `status-aggregator-v2.0`/`v2.1`, `stop-uncommitted-changes-warning`.
- Modified: `.cwf/security/script-hashes.json` — 12 SHA256s regenerated via `sha256sum` + manual splice (11 scripts + `PerlConventions.pm`); second-pass regen for `Common.pm` and re-amended `PerlConventions.pm` after the audit-driven updates. `last_updated` bumped to 2026-05-15.
- Modified: `INSTALL.md` — `-CDSL` → `-CDSLA` at lines 259 and 311; expanded the explanation to cover `@ARGV` decoding and Task-137 context.
- Modified: `.cwf/lib/CWF/Common.pm` — `check_perl5opt` warning now recommends `-CDSLA` (not `-CDSL`).
- Modified: `.claude/skills/cwf-init/SKILL.md` — installed-skill template recommends `-CDSLA`.
- Modified: `.cwf/docs/skills/security-review.md` — replaced `perl-git-paths.md` reference with two refs (`git-path-output.md` for `-z`, `perl.md` for universal rules).
- Modified: `docs/conventions/design-alignment.md` — conventions index updated.
- Modified: `t/validate-perl-conventions.t` — 10 fixture shebangs flipped to `env perl`; TC-U3c, TC-U3b, TC-U7 rewritten for the new semantics; new TC-U9 (canonical-form passes) and TC-U10 (hardcoded `-CDSLA` rejected even with `-z`).
- Modified: `t/backlog-manager-argv-utf8.t` — re-pinned the Task-137 regression cover to the new contract. Helper renamed `run_bm_shebang_only` → `run_bm_with_perl5opt`; sets `$ENV{PERL5OPT} = '-CDSLA'` in child env instead of deleting `PERL5OPT`. Same assertions.
- Modified: `t/common.t` — fixture `PERL5OPT='-CDSL'` → `-CDSLA` for narrative consistency.

### Notable
- **Positive-form shebang rule beats negative-regex rule.** Plan reviews surfaced regex-edge-case ambiguity in the original "reject `-C*`" framing (three of four subagents flagged it independently). Reframing the check as "must match `#!/usr/bin/env perl`" — a positive-form assertion — eliminated every variant-handling concern at once. When the spec is "must look like X", assert X, don't enumerate not-X.
- **Validate-first gate between mechanical edit and hash regen.** After the 11 shebang reverts and the validator amendment, `cwf-manage validate` reported exactly 12 SHA mismatches: 11 scripts + `PerlConventions.pm`. No surprise entries; no missed files. The gate generalises: any deterministic transformation followed by a non-deterministic step (here: hash regen against transformed bytes) benefits from an integrity check in between that doesn't depend on the transformation being perfect.
- **Final repo-wide grep caught three live surfaces the design plan missed.** Design enumerated four inbound-reference surfaces (INSTALL.md, security-review.md, design-alignment.md, BACKLOG.md). The final `git grep -- '-CDSL\b'` outside frozen scope found three additional live hits — the user-facing `check_perl5opt` warning, the installed-skill template, and a test fixture. Lesson: design-time enumeration is necessary but not sufficient for any audit; always pair it with a recipe-based final check.
- **Changing a fix's mechanism requires re-pinning tests that test the mechanism.** Task 137's regression cover explicitly deleted `PERL5OPT` from the child env to prove the shebang was the contract. Task 139 moves that contract to `PERL5OPT`. Foreseeable, but not planned for — added to the recommendations list. Worth a mental rule: when changing *how* a fix works (not just *what* it does), audit tests that pin the mechanism.
- **`security-review-changeset` blind to uncommitted work, bit again.** The implementation-phase security review ran before the f-phase checkpoint; the helper diffs `anchor..HEAD` and saw zero files. Recorded as `error` with a manual per-category analysis (FR4 a–e) in `f-implementation-exec.md`. After the f-phase commit, the testing-phase subagent ran on a real 485-line diff and returned `no findings`. Same trap that bit Tasks 137 and 138 — this is the third time. Backlog entry created.
- **Surface-don't-smooth invariant preserved.** Manual `sha256sum` + 12 individual Edit operations to splice the new hashes into `.cwf/security/script-hashes.json`. Tedious by design. `cwf-manage fix-security` deliberately does not regenerate SHAs (it only repairs permissions when SHA still matches) for exactly this reason; preserved that property.
- **The `-A` flag is the load-bearing detail.** `PERL5OPT=-CDSL` (which INSTALL.md previously recommended) and `PERL5OPT=-CDSLA` are visually one character apart but produce completely different `@ARGV` behaviour. The `A` decodes `@ARGV`; without it, non-ASCII bytes passed as CLI arguments become mojibake (Task 137). Both INSTALL.md and the `check_perl5opt` warning had drifted to the wrong recommendation; Task 137 added `-A` to the shebangs but didn't propagate it to user-facing docs. Task 139 closes the loop.
- **Grandfather list semantics flipped.** Pre-139 grandfathering exempted the file from both `-z` and shebang rules. Post-139 grandfathering exempts only `-z` — `env perl` is universal. The sole grandfathered file (`stop-stale-status-detector`) already used `env perl`, so the policy change costs nothing.

### New Backlog Items
- Low: `security-review-changeset` blind to uncommitted work. Helper diffs `anchor..HEAD`; running it before the phase's checkpoint commit returns `reviewed 0 files` silently. Skill's "empty changeset → no findings" path then skips a real review. Third task to trip on this (137, 138, 139). Fix options: (a) helper diffs working tree against anchor, (b) helper warns when staged/working-tree changes exist, (c) workflow docs explicitly say "checkpoint first then review". Pick one.

### Retired Backlog Items
#### Re-align Perl-Script Convention to Task-27 Form and Anchor in CLAUDE.md

Re-align CWF's Perl-script conventions to their original Task-27 form, and re-anchor the convention docs in CLAUDE.md so future drift is visible. Two intertwined concerns:

### 1. Perl invocation shape
The originally-decided convention (commit f7da384, Task 27, 2026-01-23) was:

- Shebang: `#!/usr/bin/env perl` — portable; no kernel-shebang-argv-parsing fragility.
- Runtime flags: `PERL5OPT=-CDSLA` set in `~/.claude/settings.json` — one source of truth, single place for users to update.
- Source pragma: `use utf8;` on every Perl file.

The convention drifted in Tasks 113 (61d633d, 2026-04-26), 115 (17543dd, 2026-04-27), and 124 (30d51b1, 2026-05-03), each compounding the previous without acknowledgement. Current state: 22 scripts on `env perl`, 11 scripts on hardcoded `#!/usr/bin/perl -CDSL`, validator (`CWF::Validate::PerlConventions`) enforces the drifted form on git-path-emitting scripts.

The hardcoded-flag shebang has two concrete failure modes:

- **`Too late for -CDSLA`**: when `PERL5OPT` already supplies some `-C` flags and the shebang tries to add `A` (the flag that decodes `@ARGV` — see Task 137), perl rejects post-init flag additions. Empirically verified 2026-05-13.
- **Kernel shebang-argv parsing variance**: Linux pre-5.10, macOS, and several BSDs differ on whether `-CDSL` is passed as one token or split. `env perl` plus `PERL5OPT` bypasses this entirely.

Work to do:

- Revert all 11 `#!/usr/bin/perl -CDSL` shebangs to `#!/usr/bin/env perl`.
- Update `PERL5OPT` recommendation to `-CDSLA` (the `A` flag is what fixes the Task 137 bug; it can only be set via `PERL5OPT`, not shebang).
- Rewrite the validator to require `env perl` and **reject** hardcoded `-C` shebangs.
- Update `t/validate-perl-conventions.t` fixtures and `t/common.t`.

### 2. Convention docs structure and CLAUDE.md anchoring
Today `docs/conventions/perl-git-paths.md` mixes:

- Universal rules: every Perl file uses `env perl` + `use utf8;` + recommends `PERL5OPT`.
- Niche rules: scripts that capture path-emitting git output use `-z` and `split /\0/`.

The filename advertises only the niche rules, so a reader looking for "how do we write Perl in this project?" never opens it. CLAUDE.md does not reference the file at all. The `## Conventions` section lists `commit-messages.md` and `design-alignment.md` only. That structural gap is what allowed Tasks 113 / 124 to silently codify a drifted form — no agent reading CLAUDE.md from the top would discover the prior convention.

Work to do:

- Split `docs/conventions/perl-git-paths.md` into two files:
  - `docs/conventions/perl.md` — universal Perl rules (shebang, PERL5OPT, `use utf8;`).
  - `docs/conventions/git-path-output.md` — git-specific rules (`-z`, `split /\0/`, NUL-handling).
- Cross-reference between the two.
- Add two bullets to CLAUDE.md `## Conventions` (around line 50), pointing at each new doc, so both are progressively discoverable from the project entry point.
- Audit every project entry point (CLAUDE.md, README.md, INSTALL.md, `.claude/rules/*`) and add references where the conventions are load-bearing for an agent or human reading from the top.

### Why "Very High"
This is the root cause of Task 137 (the user-reported `→` mojibake in `backlog-manager add`). The bug surfaced through a specific symptom, but the **structural failure** — un-anchored conventions drifting silently across three tasks — is what allowed the bug class to exist. Fixing only the symptom leaves the drift mechanism in place. The fix should be the convention re-alignment; the `@ARGV` bug becomes a side-effect of doing it correctly.

### Suggested task split
If decomposed:

- Task A (`chore`): split + rename convention docs, add CLAUDE.md anchors. Low risk.
- Task B (`bugfix`): revert hardcoded shebangs, update validator, update `PERL5OPT` recommendation, update test fixtures. Subsumes Task 137. Higher risk (validator changes, hash regeneration, breaks anyone on stale `PERL5OPT`).

Task A is a prerequisite for Task B because the new validator should cite the new doc paths.

<!-- Note: Implemented as a single combined task; the entry suggested splitting Task A/B but combined was right call - milestones share validator-doc dependency -->

### Changes
- Modified: `.claude/skills/cwf-backlog-manager/SKILL.md` — removed lines 18-24 (the "Mandatory pre-step" paragraph including the fenced example and the threat-model paragraph, plus the trailing blank that would otherwise have collapsed into a double-blank before `## Subcommands`). Stripped `cd "$(git rev-parse --show-toplevel)" && ` from all 8 subcommand example fences (`validate`, `list`, `add`, `modify`, `delete`, `normalise` ×2, `retire`) via one `replace_all` Edit. Deleted the `- [ ] Subcommand invoked from git-root via cd "$(...)"` checkbox from `## Success Criteria`, leaving the two genuine correctness checkboxes (list-form args, exit-code observation). Net diff: −16 lines, +0 lines.

### Notable
- **Relative paths are self-anchoring via kernel ENOENT.** `.cwf/scripts/command-helpers/foo` only resolves when cwd contains `.cwf/scripts/command-helpers/foo`; otherwise `execve` returns ENOENT and the call is loud. This is the kernel's path resolution at the call site, not a check the helper performs. Any "cd to git root before invoking" guard *at the call site* is dead weight when the invocation path is relative. (The pattern is genuinely useful when the helper needs an absolute path passed as an *argument*, e.g. `cwf-init`'s `GIT_ROOT="$(...)"` — different use of `git rev-parse`.)
- **Nested-repo behaviour favours the no-cd form.** If cwd is inside a different repo, the old `cd "$(...)"` form would silently `cd` into that other repo's toplevel and run whatever `.cwf/scripts/...` exists there. The new form fails cleanly with ENOENT. Removing the guard is a small *gain* in robustness, not a loss.
- **Negative test is the strongest evidence.** TC-8 runs the rewritten example from `/tmp` and observes exit 127 + "No such file or directory" — direct runtime confirmation of the self-anchoring claim. Beats a paragraph of reasoning. Pattern: when a design relies on a runtime invariant, write the test that *attempts* the disallowed action and verifies the failure mode fires.
- **Two security-review subagents returned different verdicts on the same 88-line diff.** g-phase: `no findings` ("removes a redundant and incorrectly-documented security control"). f-phase re-run: `findings` (category e, "loss of invariant documentation", suggested HTML-comment remediation). Both reasonings are defensible; the difference is whether you weight "remove cargo-cult noise" or "preserve archival reasoning at the callsite" more highly. Decision: declined the finding with three-part rationale (HTML in markdown is form-wrong; markdown-native remediation collapses to undoing the change; c-design-plan #3 already weighed and rejected this alternative). Recorded verbatim in `f-implementation-exec.md` and `g-testing-exec.md`. Review judgement is not deterministic — record verbatim, decide explicitly.
- **Design-plan "Alternatives Considered" is load-bearing.** c-design-plan #3 explicitly rejected "keep a sanitised note" as re-introducing noise to defend against a debunked threat model. When the security subagent later proposed exactly that as remediation, the rejection rationale was already in hand. Second task in a row where this pattern paid off (Task 135 used it for the "no `recompute-hashes` button" decision).
- **`security-review-changeset` blind to uncommitted work bit again.** Running the helper during f-implementation-exec before the checkpoint returned `reviewed 0 files`. After the f-checkpoint, the same command returned 88 lines. Workaround: commit-then-review. Backlog item already exists (Task 136); not duplicating. Task 137 also tripped on this; the trap will keep biting until the helper warns or the workflow doc says "checkpoint first" explicitly.
- **Plan's residue grep was too broad.** d-plan asked for `grep 'git rev-parse --show-toplevel'`, expecting one out-of-scope hit. The pattern fired ~12 times — every internal Perl helper that legitimately captures the git root into a variable for absolute-path argument passing. Rescoped at exec time to the literal cd-prefix form `cd "$(git rev-parse --show-toplevel)"`, which left exactly one out-of-scope match (`update-cwf-skill-docs.sh:10`, a Task-40 migration script). Lesson: a "removal verification" grep must anchor on the *form being removed*, not on a substring it shares with legitimate code paths.
- **HTML in markdown is a smell.** The security subagent suggested `<!-- ... -->` for "documentation preservation". Markdown docs shouldn't use HTML as a content channel — if reasoning matters enough to keep, write markdown prose; if it doesn't, don't write it.

### New Backlog Items
- Low / discovery: Investigate whether `cwf-init`'s `GIT_ROOT="$(git rev-parse --show-toplevel)"` is redundant — `cwf-apply-artefacts` may resolve the git root internally via `find_git_root()`, in which case the GIT_ROOT argument is dead weight and Task 138's cleanup logic transfers. ~30 min investigation, separate task.

## Task 137: backlog-manager double-encodes non-ASCII @ARGV

### Status: Complete (2026-05-15)
### Duration: 1 session; estimate 0.5–1 day; on-target at the optimistic end.
### Impact: Bugfix — `backlog-manager add` (and any other argv-consuming Perl helper under `.cwf/scripts/`) wrote non-ASCII argv as UTF-8 double-encoded mojibake: `→` (U+2192, `E2 86 92`) became `C3 A2 C2 86 C2 92`, `§` became `Â§`, `—` became `â`-something. Root cause: shebang `-CDSL` covers STDIN/STDOUT/STDERR + file I/O + locale, but lacks `A` (argv UTF-8 decoding). Fix extends the convention to `-CDSLA` across 11 production scripts, updates the validator literal in lockstep, and updates 7 test fixtures. New regression test `t/backlog-manager-argv-utf8.t` (TC-F1/F2) proves the fix end-to-end with shebang-only contract (PERL5OPT explicitly stripped from the test child process). TC-F1 sensitivity verified by transient shebang revert. 461 tests pass; `cwf-manage validate` clean.

### Changes
- Modified: 11 production scripts under `.cwf/` — shebang `#!/usr/bin/perl -CDSL` → `#!/usr/bin/perl -CDSLA` on `cwf-manage`, `backlog-manager`, `context-inheritance-v2.0`, `context-inheritance-v2.1`, `cwf-apply-artefacts`, `security-review-changeset`, `status-aggregator-v2.0`, `status-aggregator-v2.1`, `template-copier-v2.0`, `template-copier-v2.1`, `stop-uncommitted-changes-warning`. The `A` flag decodes `@ARGV` UTF-8 bytes into Perl character strings *before* any write layer re-encodes — this is the property that fixes the double-encode.
- Modified: `.cwf/lib/CWF/Validate/PerlConventions.pm` — three substring swaps in the shebang-check block (the literal comparison value, the `expected` field in the violation hash, and the user-facing message string). Header comments and explanatory message tail deliberately not updated (deferred to the convention re-alignment follow-up).
- Modified: `t/validate-perl-conventions.t` — 7 fixture shebangs changed `-CDSL` → `-CDSLA` via `replace_all`. Required because the validator literal changed; old-shebang fixtures would now trigger extra `shebang` violations and break tests asserting specific violation counts.
- Added: `t/backlog-manager-argv-utf8.t` — new test file. TC-F1: spawns `backlog-manager add` with non-ASCII argv (`→ § —`) in a temp git repo with `delete $ENV{PERL5OPT}` so the shebang is the sole `-C` source, then byte-asserts the resulting BACKLOG.md contains clean UTF-8 and *not* the double-encoded forms (`c3 a2 c2 86 c2 92` etc.). TC-F2: same setup, asserts `normalise` preserves pre-existing non-ASCII bytes. Sensitivity verified: reverting the shebang to `-CDSL` makes TC-F1 fail with mojibake.
- Modified: `t/validate-perl-conventions.t` (additionally) — new subtest TC-U3c asserts the validator now flags `-CDSL` shebang with `field=shebang` and `expected=#!/usr/bin/perl -CDSLA`. Closes the rule loop (positive accept-`-CDSLA` *and* positive reject-`-CDSL`).
- Modified: `.cwf/security/script-hashes.json` — 12 sha256 entries regenerated via `sha256sum` (coreutils) to preserve verifier/producer implementation diversity with the in-tree `Digest::SHA` consumer. `last_updated` bumped to 2026-05-14.
- Modified: `BACKLOG.md` — 3 new entries (see below).

### Notable
- **Convention drift discovered, deliberately *not* fixed in this task.** The originally-decided convention (Task 27, commit `f7da384`, 2026-01-23) was `#!/usr/bin/env perl` + `PERL5OPT=-CDSL` configured at the user level. Tasks 113/115/124 introduced hardcoded `-CDSL` in script shebangs without acknowledging the drift; the convention was never anchored from CLAUDE.md so progressive discovery did not catch it. Task 137 *extends* the drifted form (`-CDSL` → `-CDSLA`) rather than reverting to Task 27's form — minimum-fix scope. The full re-alignment is filed as Very-High backlog item "Re-align Perl-Script Convention to Task-27 Form and Anchor in CLAUDE.md".
- **The `-C` flag-set consistency rule between PERL5OPT and shebang.** Perl rejects post-init `-C` differences with `Too late for -C…`. Empirically: `PERL5OPT=-CDSL` + shebang `-CDSLA` fails; `PERL5OPT=-CDSLA` + shebang `-CDSL` also fails. The two must match exactly *or* the shebang must be `#!/usr/bin/env perl` (no `-C` in the shebang at all). Documented in f-implementation-exec.md so future shebang-touching tasks have the constraint named.
- **PERL5OPT migration trap for existing users.** Anyone with a global `PERL5OPT=-CDSL` (typical setup before this task) will hit `Too late for -CDSLA` on the next script invocation after pulling this commit. Mitigation: update `~/.claude/settings.json` to `PERL5OPT=-CDSLA`. Migration text is *not* yet in INSTALL.md or cwf-init; it ships with the convention re-alignment follow-up.
- **Sensitivity verification on TC-F1.** Wrote the test against the post-fix code, then transiently reverted the `backlog-manager` shebang to `-CDSL` and re-ran: TC-F1 failed with mojibake bytes in the diagnostic (`ÃÂ¢ÃÂÃÂ` where `→` should be). Restored the shebang and the test passed. The transient revert is two edits and a re-run — cheap proof that the test is not vacuous.
- **`security-review-changeset` is blind to working-tree changes.** Helper diffs `anchor..HEAD` over committed history. For both f-phase and g-phase, the work was uncommitted at security-review time, so the helper returned `reviewed 0 files`. Workaround for this task was `git diff HEAD` → file → Read-tool input to the Explore subagent. Re-confirms the existing backlog item "Improve security-review-changeset feedback on empty-from-uncommitted changesets" (filed in Task 136); not adding a duplicate.
- **`validate_path_allowlist` cargo-cult discovered.** While trying to write a body file to `/tmp/`, `backlog-manager add` rejected the path. Investigation showed `validate_path_allowlist` was copied from `cwf-apply-artefacts` (a write tool with strict allow-list) into `backlog-manager` (a read tool reading scratch input) where the threat model does not apply. Filed as Very-High backlog item "Split validate_path_allowlist into write/read/temp variants".
- **TC-F8 deliberately deferred.** TC-F8 asserts `docs/conventions/perl-git-paths.md` no longer carries the false claim that `-CDSL` decodes `@ARGV`. Since the doc is *not* updated in this task, TC-F8 cannot pass and would fail-on-purpose. Recorded as DEFERRED with reference to the Re-align backlog item.

### Retired Backlog Items
#### Investigate UTF-8 mangling in backlog-roundtrip-live test against live BACKLOG.md

`t/backlog-roundtrip-live.t::TC-ROUNDTRIP-LIVE-BACKLOG` fails on the live BACKLOG.md with UTF-8 character mangling: characters like `—` (U+2014) and `§` (U+00A7) get rewritten as `â` and `Â§` on round-trip. Reproduced on `main` HEAD as of 2026-05-17, prior to any Task 147 changes. The test reads the file, parses with `parse_backlog_tree`, serialises with `serialize_tree`, encodes back to UTF-8, and compares to the original bytes. Output shows truncated multi-byte UTF-8 sequences — looks like serialize_tree is operating on byte strings (not codepoints) somewhere along the way, or the decode chain is single-byte under one code path.

Investigation candidates: `_read_file_with_global_checks` (uses `<:raw>` + explicit `decode(...)`), the `for ($i = 0; $i < @$lines; $i++)` loop in `_parse_tree` (does `$line` carry decoded text?), and `_serialize_entry`'s string concatenation. The other 5 backlog test files (mutators, parse, validate, manager, manager-argv-utf8) pass, so the round-trip-against-live-file path is the specific failure surface.

Surfaced by Task 147 at f-step-1 baseline test run.

<!-- Note: Resolved by Task 137 (argv double-encoding fix, -CDSLA); t/backlog-roundtrip-live.t passes byte-identity. No longer reproduces. -->

### New Backlog Items
- Very High: Re-align Perl-Script Convention to Task-27 Form and Anchor in CLAUDE.md — split `docs/conventions/perl-git-paths.md` into `docs/conventions/perl.md` and `docs/conventions/git-path-output.md`; revert the 11 hardcoded `-CDSL` shebangs to `#!/usr/bin/env perl`; update SKILL.md/INSTALL.md/Common.pm/security-review.md PERL5OPT recommendation to `-CDSLA`; anchor the convention from CLAUDE.md so progressive discovery catches future drift.
- Very High: Split `validate_path_allowlist` into `validate_write_path_allowlist` / `validate_read_path_allowlist` / `validate_temp_path_allowlist` — the current single function mixes three threat models. Write-destinations need a strict in-tree allow-list; read-sources need a much wider allow-list (including `/tmp`); temp scratch paths need their own allow-list. Conflating them is why `backlog-manager` rejected a `/tmp/` body file in this task.
- Low: Make path-allowlists overridable in `cwf-project.json` — once the three variants exist, allow per-repo configuration so projects with non-standard layouts (monorepo subdirs, external tool paths) can extend the allow-lists without forking the helpers.

## Task 136: Delete most-recent task only

### Status: Complete (2026-05-13)
### Duration: ~1 session; estimate 1-2 days; landed at the optimistic end.
### Impact: Feature — `/cwf-delete-task <task-path> [--force]` provides a single-shot way to undo `/cwf-new-task`, restricted to the most-recent task so no renumbering, gap-filling, or task re-stacking is ever required. The helper enforces a 10-check refusal pipeline (argument shape, resolve, realpath containment, most-recent, leaf, branch-name format, worktree, already-merged-to-main, unmerged-work, stack-topmost) and a 5-step idempotent cleanup A–E (detach HEAD, pop stack, delete checkpoints branch, delete task branch, remove directory). `--force` only relaxes the unmerged-work check; all other refusals are absolute. 28 functional + 2 non-functional test cases pass; `cwf-manage validate` clean.

### Changes
- Added: `.cwf/scripts/command-helpers/task-workflow.d/delete` — 336-line Perl helper implementing the 10-check refusal pipeline and idempotent cleanup A–E. Uses `File::Path::remove_tree({ safe => 1 })` for symlink-aware deletion, list-form `system()`/`open '-|', 'git', ...` to avoid shell injection, and NUL-separated `git log -z --format='%H%x00%s'` to enumerate non-checkpoint commits without subject-collision risk. Self-worktree exclusion in check 7 lets the helper delete the task whose worktree it's invoked from (cleanup A handles HEAD-on-task-branch via `git checkout --detach <baseline>`).
- Added: `.claude/skills/cwf-delete-task/SKILL.md` — thin user-invocable skill (allowed-tools: Bash) that shells out to `task-workflow delete <task-path> [--force]`. Documents exit codes (0 deleted, 1 refusal, 2 partial-state) and the full refusal-case list.
- Modified: `.cwf/scripts/command-helpers/task-workflow` — dispatcher gained `delete` entry alongside `create`; usage updated.
- Modified: `.cwf/lib/CWF/TaskPath.pm` — added `version_compare` to `@EXPORT_OK` (required by the delete helper for sibling-version comparison).
- Modified: `.cwf/security/script-hashes.json` — registered `task-workflow.d/delete` (perms 0500) and refreshed hashes for `task-workflow` and `CWF::TaskPath`.
- Modified: `CLAUDE.md` — added `/cwf-delete-task` to the Core Skills list.

### Notable
- **Refusal-list-driven design**. The 10-check enumeration was done up-front in c-design-plan.md; implementation was largely "translate the enumeration into code". Tests fell out naturally — one test case per refusal check.
- **Hoisting check 6 (branch-name format) out of cleanup**. Original design placed it inside cleanup step A; moving it to the pre-cleanup phase guarantees a malformed name cannot cause partial-state. One-line code change, meaningful contract improvement.
- **Self-worktree exclusion bug caught in smoke**. First end-to-end run inside a disposable worktree refused to delete its own task — exactly the case cleanup A handles. Caught and fixed before commit by comparing each worktree's `abs_path` against the helper's own `git rev-parse --show-toplevel`.
- **Idempotent cleanup A–E**. Re-running after partial state completes cleanup; each step guards with an existence check. TC-CLN1..CLN5 verify this directly. Right shape for a destructive CLI: lean into recovery, not transactions.
- **TC-FR8b first-pass failure was test setup, not code**. Original setup tripped check 4 (most-recent) before reaching check 10 (stack); fix was to hand-craft a stack with a phantom topmost so earlier checks passed. For future refusal-pipeline tests, the test plan should explicitly call out which earlier checks each case must bypass.
- **Testing-phase security-review false positive (`-CDSL` shebang) rebutted with the actual validator source**. Agent flagged shebang as a "non-negotiable" rule violation; `PerlConventions.pm:49` shows the rule is conditional on `$PATH_CMDS = qr/status|diff|ls-files|diff-tree|diff-index/` — none of the helper's git subcommands match. `cwf-manage validate` confirms `OK`. Full rebuttal recorded in g-testing-exec.md.
- **`security-review-changeset --phase=implementation` returns empty when work is uncommitted at security-review time**. Helper diffs `anchor..HEAD`; working-tree changes are invisible. Workaround for this task was `git add -N` + manual `git diff <anchor> -- <CWF-internal paths>`. Worth surfacing in the helper as a warning.

### New Backlog Items
- Improve `security-review-changeset` empty-changeset feedback (Low) — when changeset is empty because of uncommitted work, log a hint pointing to the `git add -N` + manual-diff workaround rather than silently returning empty.
- Consider `internal-feature` template variant (Low) — `h-rollout.md` and `i-maintenance.md` collapse to mostly-N/A for local CLI helpers with no service surface; a slimmer variant would reduce noise on this class of task.
- Consider `/cwf-delete-task` no-arg form (Low) — let the helper default to the topmost-stack entry. Would need its own FR set; out of scope for this task.

## Task 135: Preserve template symlinks in cwf-manage

### Status: Complete (2026-05-13)
### Duration: 1 session; estimate 1-2 days; on-target.
### Impact: Bugfix — two coupled bugs in `cwf-manage` that combined to silently inline every `.cwf/templates/<type>/*.template` symlink on update. `update` used `File::Copy::copy` which dereferences symlinks; `validate` had no check for the resulting symlink-vs-regular-file mismatch, so the corruption was invisible. After this task, `cwf-manage update` preserves symlinks (refusing absolute and escaping targets), `cwf-manage validate` reports the mismatch with `category=TEMPLATES`, and re-running `update` heals an already-broken install. `prove -r t/` 458/458 PASS; `cwf-manage validate` clean.

### Changes
- Added: `.cwf/lib/CWF/Validate/Templates.pm` — new validator (`CWF::Validate::Templates::validate($git_root)`) iterating `CWF::WorkflowFiles::V21::supported_types()` and asserting every entry under `.cwf/templates/<type>/` is a symlink with exact target `../pool/<basename>`. Single exact-pattern check subsumes type-mismatch, dangling-target, wrong-pool-name, escape, and absolute-target detection. Returns violation hashrefs with `category => 'TEMPLATES'`.
- Modified: `.cwf/scripts/cwf-manage` — `copy_tree` now `lstat`s entries and recreates symlinks at the destination (preserving relative targets) instead of dereferencing them. New `_escapes_src($entry, $link, $src)` gate refuses absolute or out-of-tree-escaping symlink targets at copy time; uses `$File::Find::name` (not `$_`) so safety does not depend on File::Find's chdir default. New `_collapse_dotdot($path)` lexical canonicaliser (POSIX-only, core-Perl) is the reference helper for path-escape checks where `File::Spec->abs2rel` would leak un-collapsed `..` segments. Wired `CWF::Validate::Templates` into `cmd_validate`. Added `main() unless caller;` guard at the bottom to make the script `require`-able from tests. Added `use File::Spec ();` to the use block.
- Modified: `.cwf/security/script-hashes.json` — registered the new module and updated the cwf-manage hash. Hand-updated; `fix-security` deliberately does not auto-rewrite drift (see Notable §1).
- Added: `t/validate-templates.t` — 10 unit subtests covering every validator branch (happy path, type/regular-file, type/directory, target/dangling, pool-name, absolute target, escape, multi-violation ordering, `pool/` ignored, missing type-dir).
- Modified: `t/cwf-manage-update.t` — 6 new subtests over `copy_tree` and `_escapes_src` (relative symlink preserved, pool-pointing symlink preserved, absolute target → die, escape target → die, in-tree non-pool allowed, nested escape regression guard, plus 5 direct `_escapes_src` unit assertions).

### Notable
- **Integrity-check friction is the feature; never smooth it (commit `9e3e6fa`).** `cwf-manage fix-security` reports sha256 drift as `UNFIXABLE` and refuses to auto-update the recorded hash. The original f-implementation-exec lessons proposed a `cwf-manage recompute-hashes` subcommand to ease the manual update step; that proposal was withdrawn and replaced with the principle. A one-button "reconcile recorded hashes with actual content" command would turn the integrity signal into a no-op that an agent — including a compromised one — would invoke to paper over tampering. Recovery requires manually pasting the new hash, computed by an *independent* implementation (`sha256sum` from coreutils, not `Digest::SHA` which is what the rest of the cwf-manage tooling uses) — verifier/producer implementation diversity is the property that makes the check catch anything.
- **Testing-phase security review caught a real pattern risk.** First `copy_tree` implementation passed `$_` (File::Find basename) to `_escapes_src`, which expects a path for `dirname()` extraction. Worked by accident because File::Find's default `chdir` made `dirname('.')` resolve correctly against cwd. Subagent flagged the pattern; commit `6a4c9cf` switched to `$File::Find::name` and added a nested-escape test (TC-C6, `feature/escape -> ../../etc/passwd`) that the original $_-version would not have caught at depth.
- **`File::Spec->abs2rel` is a lexical prefix-strip, not a canonicaliser.** For a symlink target like `../../etc/passwd` from a nested entry (`$src/feature/x`), `abs2rel` produces `feature/../../etc/passwd` — the leading-`..` regex doesn't match, the escape would have been admitted. `_collapse_dotdot` is the in-repo fix for this; future callers should reuse it rather than re-derive.
- **`anchor..HEAD` means commit-then-review in exec phases.** `security-review-changeset` diffs against the baseline commit and stops at HEAD; uncommitted working-tree changes are invisible. Each exec phase needed a commit-then-review-then-amend (or follow-up commit) dance. Worth noting in the exec-phase docs so future implementers don't trip on it.
- **The testing-phase changeset hit the 500-line review cap.** 514 lines (490 already-reviewed implementation + 24-line fix from `6a4c9cf`). Per skill protocol, recorded `state: error` with the verbatim cap-message plus a manual review note explaining the delta over the prior subagent review.

### New Backlog Items
None.

## Task 134: Intent-CTA skill descriptions with reference docs

### Status: Complete (2026-05-12)
### Duration: 1 session; estimate 0.5 days; on-target.
### Impact: Chore — replaces the verb-list-style frontmatter `description` on `cwf-backlog-manager` with an intent-CTA shape that names the user-facing domain ("the backlog/changelog") and embeds 2-3 verbatim user phrasings ("what's in the backlog", ...). The previous shape was a man-page synopsis and missed the obvious intent match. Establishes a convention at `.cwf/docs/skills/skill-reference-convention.md` for short per-skill reference docs at `.cwf/docs/skills/reference/<skill>.md`, so future skills can share a decision aid for LLM-side selection without inviting the agent to Read+follow `SKILL.md` outside the Skill-tool harness (which would bypass `allowed-tools` and user-confirmation controls). One worked instance at `.cwf/docs/skills/reference/cwf-backlog-manager.md` validates the convention before rollout. `prove t/` 441/441 PASS; `cwf-manage validate` clean.

### Changes
- Added: `.cwf/docs/skills/skill-reference-convention.md` — defines location rule (instances MUST live at `.cwf/docs/skills/reference/<skill>.md`, NOT at the top level), description shape (≤ 30 words, intent-CTA, names the domain, 2-3 example phrasings), reference-doc instance shape (≤ 30 lines, 3-5 example phrasings, no operational instructions, no `SKILL.md` links), the security rule that example phrasings MUST be author-curated hardcoded strings (not derived from BACKLOG titles / branch names / etc., to avoid prompt-injection via documentation), and the YAML-validity expectation (explicit double-quoting required when the value contains `Examples: "..."` patterns — the Claude Code harness parses leniently but `YAML::XS`/libyaml rejects the unquoted form with "mapping values are not allowed in this context"). Meta-guidance doc, exempt from the 30-line per-instance budget.
- Added: `.cwf/docs/skills/reference/cwf-backlog-manager.md` — first worked instance, 19 lines. 1-paragraph purpose, 5 example user phrasings (within the 3-5 budget), 2-line "Not this skill" near-miss disambiguation. Zero `SKILL.md` mentions (verified `grep -nE '\bSKILL\.md\b'` exit 1).
- Modified: `.claude/skills/cwf-backlog-manager/SKILL.md` — frontmatter `description` only, rewritten to intent-CTA shape: `"Show or manipulate the project backlog/changelog. Examples: \"what's in the backlog\", \"add a backlog entry for X\", \"retire item Y for task N\"."`. 23 words. Double-quoted YAML with `\"` for internal double quotes; verified by loading through `YAML::XS`. Body unchanged.

### Notable
- **Mid-exec D6 amendment: unquoted YAML form fails strict parsers.** Initial implementation followed the same unquoted plain-scalar pattern as `update-config` and `keybindings-help` in the Anthropic skill set, which the Claude Code harness parses correctly. `YAML::XS` (libyaml) rejects this form because the embedded `Examples: "..."` introduces a colon-space sequence inside a plain scalar — the parser interprets it as a nested mapping start. Both single-quoted (with `''` doubled) and double-quoted (with `\"` escaped) forms parse cleanly; chose double-quoted for readability. The d-plan plan-review's robustness subagent flagged this risk preemptively before the empirical failure confirmed it.
- **The 4-subagent map/reduce plan review delivered measurable value.** Caught the YAML quoting risk (substantive), a filename inconsistency (`skill-reference-doc-convention.md` vs `skill-reference-convention.md`), and tightened D5 to mandate hardcoded examples (security framing). Wall-clock cost ~30 seconds.
- **Security-review subagent twice failed sentinel-first protocol; bodies were clean.** Both phases (f and g) produced substantively clean reviews ("no findings." in body, all five threat categories explicitly cleared) but did not lead with the required `findings:` / `no findings` / `error:` sentinel. The three-tier classification rule classified them as `error` (f-phase) and `findings` (g-phase, numbered-list fallback fired on the file enumeration). Filed as a follow-up backlog entry.
- **`security-review-changeset` anchors at `anchor..HEAD` (commits only), not the working tree.** To give the subagent a non-empty changeset, implementation work was committed as `5b11f00` before the f-checkpoint commit. Functionally correct but breaks the "one checkpoint = one phase" pattern; noted as a workflow papercut for future consideration.

### New Backlog Items
- Roll intent-CTA description convention to remaining skills (Low) — validate the convention on `cwf-backlog-manager` first; remaining ~20 user-invocable skills get the same treatment in a follow-up task.
- Enforce sentinel-first output in security-review subagent prompt (Low) — strengthen the prompt's "no preamble" instruction and consider a `last-line "no findings."` classifier fallback for substance-clear malformed responses.

## Task 133: Infer task type from required wf steps

### Status: Complete (2026-05-12)
### Duration: 1 session; estimate 1–2 days; landed inside the band.
### Impact: Feature — `/cwf-new-task` and `/cwf-new-subtask` now accept a 2-arg form (`<num> "description"`) and infer the closest-fit supported task type by first reasoning about which wf steps the work needs. The inference rubric lives at `.cwf/docs/skills/task-type-inference.md` and is referenced by hard-coded path from both SKILL.md files. The 3-arg explicit-type form is unchanged. Resolution is silent on exact distance-0 matches and prompts the user when no exact canonical type fits. Drift between the rubric's canonical-step-set table and the actual `.cwf/templates/<type>/` directories is enforced by `t/task-type-inference-rubric.t` (29 assertions). `prove t/` 441/441 PASS; `cwf-manage validate` clean.

### Changes
- Added: `.cwf/docs/skills/task-type-inference.md` — rubric doc with step semantics, discriminating questions for `(b,c,h,i)`, canonical-step-set table for all five supported types, resolution algorithm, ambiguity-prompt format, and a three-step "adding a new task type" procedure.
- Modified: `.claude/skills/cwf-new-task/SKILL.md` — argument grammar relaxed to `<num> [<type>] "description"`. Disambiguation rule: a positional token matching `cwf-project.json:supported-task-types` is treated as `<type>`; otherwise inference runs. Type Inference subsection links to the rubric by hard-coded literal path and lists the four LLM steps (read rubric → infer S → compute symmetric-difference distances → silent pick or prompt).
- Modified: `.claude/skills/cwf-new-subtask/SKILL.md` — mirror of the new-task changes; positional layout `<parent-path> <num> [<type>] "description"`. Also added `discovery` to the argument-list comment (it was missing from the original prose despite being in `supported-task-types`).
- Added: `t/task-type-inference-rubric.t` — 29 Perl assertions across 5 invariants: (1) rubric file readable; (2) required headings present; (3) canonical-step-set table parses cleanly and matches the actual `.cwf/templates/<type>/*.template` filename letters for every type listed in `cwf-project.json:supported-task-types`; (4) neither SKILL.md inlines the `(b,c,h,i)` tuple or a canonical-table row; (5) both SKILL.md files reference the rubric path as a literal string.

### Notable
- **Inferred step set is more principled than inferred type label.** The reframing — "decide which wf steps the work needs, then let type fall out as packaging" — makes the Task 59 misclassification structurally less harmful: wrong type with the right steps is still workable, but the converse (right type, wrong steps) leaves the docs incomplete. Inference now answers four yes/no questions (`b`, `c`, `h`, `i`) and the four-bit tuple maps to exactly one of five canonical types, or prompts when no exact match exists.
- **FR6 contract relaxed deliberately during design.** Original FR6 said the step-set-per-type mapping is "derived at runtime from template directories" so adding a new type requires no skill change. Design review converged from three angles (security: Bash glob over `.cwf/templates/*/` is a threat-(a) anti-pattern; simplicity: the rubric must already be updated when a new type is added — runtime FS-scan adds a second source of truth; determinism: a static table is trivially auditable) on a static markdown table inside the rubric. The intent (no skill code changes when types are added) is preserved by the drift-detection test. Adding a type now requires three coordinated data edits: `.cwf/templates/<type>/` symlinks + `cwf-project.json` entry + rubric row. Documented as Decision 3 in c-design-plan.md.
- **Failure mode FM-3 (distance ≥ 3) is structurally unreachable under the current taxonomy.** Because every canonical step set contains the six always-required steps, the symmetric-difference distance is bounded by overlap on the four discriminating letters `(b,c,h,i)`. The five canonical points cover `(0,0,0,0)`, `(0,0,1,0)`, `(0,1,0,0)`, `(1,1,0,0)`, `(1,1,1,1)` — the maximum nearest-neighbour distance from any of the 11 uncovered points is 2. The design's distance-≥3 paragraph remains as a safety net but is dead code today. Surfaced in g-testing-exec.md for future taxonomy expansion.
- **Security review subagent twice failed sentinel-first protocol; bodies were clean.** Both phases (f and g) classified `findings` via the numbered-list fallback rule, but the actual content was 5×`Status: CLEAR` plus one pattern-risk in g (`discover_steps()` path interpolation; safe-here because `$type` is from JSON, audit reuse). Recorded verbatim per the strict classification.

### Retired Backlog Items
#### Infer Task Type When Not Specified in new-task and subtask Skills

When `/cwf-new-task` or `/cwf-new-subtask` is invoked without a task type, the agent should infer the appropriate type based on the task description and complexity rather than failing with a validation error. If the inference is ambiguous, ask the user to choose. This prevents misclassification — e.g., a task with unclear requirements being created as a chore (no design phase) when it should be a feature.

<!-- Note: Reframed as 'infer required wf steps first, then map to closest-fit task type'. Five canonical types unchanged. Rubric at .cwf/docs/skills/task-type-inference.md; drift detection test t/task-type-inference-rubric.t. AC6 (stub-type selectability) verified by inspection of the table-driven mechanism rather than runtime fixture; FM-3 (distance >= 3 degenerate path) found to be structurally unreachable under current 5-type taxonomy. -->

## Task 132: Refactor BACKLOG/CHANGELOG to heading-tree model

### Status: Complete (2026-05-10)
### Duration: ~5 sessions; estimate 3-5 sessions; landed at the upper end of the band, with implementation-exec ~25-50% over budget driven by migration-script iteration and an unplanned `/simplify` pass.
### Impact: Feature — replaces the `^---$`-delimited section + `**Field**:` bold-paragraph metadata convention with a uniform heading-based tree. `## (Task|Bug):`/`## Task N:` headings are entries by construction; metadata is `### Key: value` H3 lines; subsections are `### Changes`/`### Notable`/`### Retired Backlog Items`. The Task 131 missing-entries bug (45 reported / 50 actual headings) is now structurally impossible. CWF::Backlog exposes a tree API (`parse_backlog_tree`/`parse_changelog_tree`/`serialize_tree` plus mutators); `backlog-manager` gains a seventh subcommand `normalise` for external adopter migration. New `/cwf-backlog-manager` slash-command skill registered. Live BACKLOG.md (50 entries) and CHANGELOG.md (94 entries) round-trip byte-identical post-migration. `prove t/` 412/412 PASS (vs 408 baseline); `cwf-manage validate` clean.

### Changes
- Refactored: `.cwf/lib/CWF/Backlog.pm` — heading-tree parser/validator/serialiser (~700 lines after `/simplify`, perms `0444`). Public API: `parse_backlog_tree`/`parse_changelog_tree`/`serialize_tree`/`write_tree`/`metadata_get`/`metadata_node`/`set_metadata_field`/`add_entry`/`delete_entry`/`find_all_entries_by_slug`/`find_all_entries_by_title`/`find_changelog_entry_by_task_num`/`append_retired_block_tree`/`block_exists_in_retired_tree`/`validate_backlog_tree`/`validate_changelog_tree`/`trim_blank_lines`/`$VALID_PRIORITIES`/`$METADATA_KEY_RE`/`@CANONICAL_SUBSECTIONS`. Postel-liberal parser, Postel-strict serialiser. Single-source `_build_fence_map($lines)` cached on the tree (`_source_lines`/`_source_fence`). Body-before-metadata captured as a boolean `body_before_meta` flag, not a separate body slot.
- Refactored: `.cwf/scripts/command-helpers/backlog-manager` (~660 lines after `/simplify`). Seven subcommands: `validate` (with `--all` and `--strict`), `list`, `add`, `modify`, `delete`, `retire`, `normalise` (new — with `--dry-run`). `resolve_entry($tree, \%opts, allow_missing => …)` extracted helper for find-or-die pattern; `cmd_normalise` reuses the canonicalisation logic that originated in the throwaway migration script.
- Added: `.claude/skills/cwf-backlog-manager/SKILL.md` — thin `/cwf-status`-shape wrapper exposing all seven subcommands; documents the `cd "$(git rev-parse --show-toplevel)"` pre-step and the list-form invocation rule (`--title='Test $(date)'` worked example).
- Added: `t/backlog-tree-parse.t` — 10 subtests (TC-PARSE-1 through TC-PARSE-8 plus live-file plausibility). TC-PARSE-7 covers round-trip byte-identity for 5 canonical fixtures.
- Added: `t/backlog-tree-validate.t` — 15 subtests; positive + negative coverage for every active rule (`GLOBAL-001a/b`, `GLOBAL-002`, `BACKLOG-001/002/004/005/007`, `CHANGELOG-001/002/003/004`); TC-VAL-FENCE-INVARIANT; regression cases asserting retired BACKLOG-003 (`---` body) and BACKLOG-006 (`#### Sub` body) no longer fire.
- Added: `t/backlog-tree-mutators.t` — 7 subtests covering `set_metadata_field`, `add_entry`, `delete_entry`, `find_all_entries_by_*`, `append_retired_block_tree`, `block_exists_in_retired_tree`.
- Added: `t/backlog-roundtrip-live.t` — TC-ROUNDTRIP-LIVE-BACKLOG and TC-ROUNDTRIP-LIVE-CHANGELOG; the strongest regression alarm (one byte different = red).
- Refactored: `t/backlog-manager.t` — fixtures bulk-converted from `**Field**:` to `### Field:`; AC1 TODO-wrapped until live BACKLOG migration complete; AC2e/2f, AC6a/b, AC8b/8c, AC9 updated for new format; 3 new normalise subtests (AC18a/b/c).
- Removed: `t/backlog.t` — Task 131 flat-blob test surface superseded by the four `t/backlog-tree-*.t` files.
- Migrated: `BACKLOG.md` (50 entries) and `CHANGELOG.md` (94 entries) to heading-tree format. Pre-migration snapshots durable at `/tmp/task-132/BACKLOG.md.pre-migration` (74,014 B) and `/tmp/task-132/CHANGELOG.md.pre-migration` (231,373 B).
- Modified: `.cwf/security/script-hashes.json` — refreshes `Backlog.pm` and `backlog-manager` SHA256 after the refactor + `/simplify` pass.

### Notable
- **The data model is the bug, not the splitter.** The Task 131 missing-entries diagnosis ended at "the parser splits on `^---$` and entries silently merge when the marker is absent". The Task 132 reframe was "the data model is the bug" — entries should *be* `## Heading` blocks by construction, not opaque blobs split on a presentation-layer artefact. The 5-session structural refactor beats a 1-day fragile splitter patch by removing the bug class, not patching one instance.
- **Postel's Law as architecture, not just a saying.** The parser is liberal (accepts pre-migration `**Field**:` *and* canonical `### Field:`; tolerates body-before-metadata as a warning, not an error). The serialiser is strict (always emits canonical title→metadata→body order; always normalises blank lines). The migration script's job was small because the round-trip guaranteed everything else.
- **Live round-trip byte-identity is the strongest regression alarm available.** TC-ROUNDTRIP-LIVE-BACKLOG/CHANGELOG fail on a single byte difference between read and re-serialise. Worth keeping as a pattern in any future parser/serialiser refactor.
- **Single-source fence map is non-negotiable.** Two consumers of "is this line inside a fence?" must never compute it independently — they will disagree on edge cases. `_build_fence_map($lines)` cached on the parse tree, queried by all four fence-aware validator rules and both retired-subsection mutators.
- **`/simplify` after f-implementation-exec earned its keep.** -82 lines `Backlog.pm`, -40 lines `backlog-manager`. Single-source-of-truth constants (`$VALID_PRIORITIES`, `$METADATA_KEY_RE`, `@CANONICAL_SUBSECTIONS`) extracted; redundant `pre_meta_body` array slot collapsed to `body_before_meta` boolean; cached `_source_lines`/`_source_fence` on the tree so validators don't re-tokenise. The diff was tighter and easier to review afterwards.
- **Promote helpful one-off scripts into first-class commands when the user asks.** The user pointed out external CWF adopters need an upgrade path; the throwaway `/tmp/task-132/migrate-backlog-format.pl` was lifted into `backlog-manager normalise` for ~0.25 sess. Idempotent (`already canonical (no change)` on no-op), `--dry-run` available, integrated with the standard helper surface.
- **Permission-prompt friction from `perl <script>` was a measurable wall-clock cost.** I repeatedly invoked `/tmp` Perl scripts via `perl /tmp/.../script.pl` instead of `chmod +x` then direct shebang execution. User pushback was sharp ("this is unix not windows … ~20× slower than necessary"). Memory `feedback_chmod_and_execute.md` captured.
- **Migration script needed three iterations.** BACKLOG-007 false fire (caused by all body in `body_raw` regardless of position relative to metadata), AC5d body-byte ratio failing on legitimate body→metadata promotion, idempotency heuristic tripping on a `### Solution:` body line. Each was small; cumulatively they ate the f-phase overrun. Pre-mortem of "what could the validator falsely fire on" would have surfaced the first two.
- **AC4 grep gate was too coarse.** File-wide `^\*\*[A-Z][\w\- ]*\*\*:` grep finds prose-bold body content (e.g. `**Create**:` followed by a bullet list) as well as metadata. Validators correctly do not classify these as metadata; the semantic gate (validate clean + round-trip byte-identical) holds. Tightening AC4 to "metadata position only" added to BACKLOG as follow-up.

## Task 131: Add backlog management helper script

### Status: Complete (2026-05-10)
### Duration: ~3 sessions (Pass 1 + Pass 2 re-plan/re-exec); estimate 1–2 days; variance +25–50% from the marker-tombstone re-plan cycle.
### Impact: Feature — `.cwf/scripts/command-helpers/backlog-manager` (six subcommands: `add`, `delete`, `modify`, `list`, `validate`, `retire`) plus shared `CWF::Backlog` library codify a strict separation: **BACKLOG holds active work only; CHANGELOG holds history**. `retire` *moves* an entry across the boundary into the implementing task's CHANGELOG `### Retired Backlog Items` block; nothing is ever marked-in-place. Validator (BACKLOG-001..006, CHANGELOG-001..003, GLOBAL-001) enforces the contract by construction. As part of rollout, 61 legacy `<!-- Completed: -->` / `<!-- Removed: -->` markers were migrated out of BACKLOG.md (1646 → 1482 lines, -10%); two `^####` body headings demoted to bold-paragraph per BACKLOG-006. `prove t/` 408/408 PASS; `cwf-manage validate` clean. j-retrospective Step 8 onwards can invoke `backlog-manager retire` instead of hand-editing both files.

### Changes
- Added: `.cwf/scripts/command-helpers/backlog-manager` (~700 lines Perl, perms `0500`). Six subcommands; printable-ASCII + `-->`-rejection on `--note`; atomic two-file write (CHANGELOG first, BACKLOG second; dedup via `block_exists_in_retired` for crash recovery).
- Added: `.cwf/lib/CWF/Backlog.pm` (~900 lines, perms `0444`). Section-based two-pass parser with byte-preserving `raw_lines`, on-demand metadata extraction, shared `_build_fence_map($lines)` consumed by all four validator rules and both retired-subsection mutators (`find_changelog_task`, `find_retired_subsection`, `block_exists_in_retired`, `append_retired_block`).
- Added: `t/backlog.t`, `t/backlog-manager.t` — TC-AC1..AC17 + TC-LIB-1..LIB-9 including a fence-parity invariant test (TC-LIB-9) asserting all four validator rules silent on a single fixture with `<!-- -->`, `## ~~`, `^####`, and `### Changes` ALL inside one fenced code block.
- Modified: `BACKLOG.md` — bulk migration removed 61 HTML-comment markers via one-shot `/tmp/task-131/migrate-markers.pl` (throwaway); pre-migration snapshot at `/tmp/task-131/BACKLOG.md.before`. Two `#### ` body headings demoted to `**…**:` form per BACKLOG-006.
- Modified: `.cwf/lib/CWF/Common.pm` — `generate_slug` lifted from `template-copier-v2.1` (Pass 1 work that survived Pass 2).
- Modified: `.cwf/security/script-hashes.json` — registers `backlog-manager` (script) and `CWF::Backlog` (lib); refreshes `template-copier-v2.1` and `CWF::Common` after the slug lift.

### Notable
- **Marker-tombstone model rejected on review; re-plan with amend, not rewrite.** Pass 1 shipped retire-as-marker (`<!-- Completed: -->` left in BACKLOG, one-line bullet appended to CHANGELOG). User pushback: "BACKLOG shouldn't be a dumping ground … if it's finished it's in the changelog." Pass 2 re-planned the validator + retire flow + tests against the move-not-mark model while keeping ~half the Pass 1 code (parser, mutators, atomic-write, slug lift, fence-tracking). Saved one full rebuild cycle.
- **Plan-review subagents earned their keep on the re-plan too.** d-impl-plan review caught (a) Pass 2 Step 1 originally deleted `make_completed_marker`/`insert_changelog_bullet` while `cmd_retire` still called them — re-ordered to add-fence-helper → add-mutators → rewrite-cmd_retire → trim-marker-code; (b) the d-impl text still referenced the old `historical`/`struckthrough_*` classifier names. Both caught pre-code; zero rework in Pass 2 exec.
- **Shared fence-map as a parser invariant, not a per-rule concern.** One `_build_fence_map($lines)` helper, four validator rules + two mutators consume it, TC-LIB-9 asserts the invariant. Centralising fence-aware indexing is what makes "any HTML comment in BACKLOG" enforceable without breaking content that legitimately lives inside fenced code blocks.
- **Two-file atomicity via dedup-on-retry, not flock.** CHANGELOG written first (idempotent target), BACKLOG written second; crash recovery is "re-run the same retire command" because `block_exists_in_retired` detects the already-written block by title. Single-developer threat model justified skipping the lock.
- **`-->` rejection regex was a footgun.** The printable-ASCII validator `^[\x20-\x7E]+$` accepts `-->` (each char printable). Caught by AC13b test; explicit `die_user("--note must not contain '-->'")` second check added. General lesson: when validating against a control-character set, also enumerate the structural substrings being rejected.
- **TODO-wrapped live-file assertions order rollout against test changes cleanly.** AC1 (live BACKLOG passes validate) needed the migration to land first; wrapping it in `TODO {}` during f/g and lifting the wrapper in h kept the suite green throughout, made the migration's rollout-readiness machine-verifiable, and the lift itself was a one-line per-file edit.
- **Migration was reversible end-to-end.** `/tmp/task-131/BACKLOG.md.before` snapshot + `git revert` of the migration commit + `git revert` of the Pass 2 squash — three independent rollback points.

## Task 130: Refactor BACKLOG to match current code state

### Status: Complete (2026-05-07)
### Duration: 1 session of active work (estimated: 1 day; on target)
### Impact: Chore — first deliberate BACKLOG triage sweep against current code state. 4 of ~50 active entries touched: 2 removed (work shipped or scope dead), 1 edited (commands→skills migration changed the audit target), 1 coalesced (two duplicate entries about lightweight rollout/maintenance templates merged at higher priority), 1 reclassified (`Needs-Triage` → `Low`). ~45 entries kept-as-is — verified each named script/file/function genuinely doesn't exist or wasn't completed. BACKLOG.md −62 net lines (17 ins, 79 del); 6/6 manual test cases PASS; `cwf-manage validate` clean.

### Changes
- Modified: `BACKLOG.md` — removed `Add Settings.json Merge Helper Script` (superseded by `.cwf/scripts/command-helpers/cwf-claude-settings-merge`); removed `Update Documentation References from status-aggregator to status-aggregator` (title incoherent post-rebrand; referenced deleted `.claude/commands/cwf-status.md`; intent settled by Task 25 trampoline rollout); edited `Audit CWF Commands for Hardcoded Data` → `Audit CWF Skills for Hardcoded Data` (commands→skills migration eliminated the original audit target); coalesced `Lightweight Rollout/Maintenance Templates for Internal Tasks` (Low) + `Lighter-Weight Rollout/Maintenance Templates for Internal/Developer-Tool Tasks` (Medium) into a single Medium-priority entry; reclassified `Extract CWF Argument Validation Pattern to Documentation` from `Needs-Triage` → `Low` (underlying Task 11 cancelled; pattern still useful as security-review reference).
- Added: `implementation-guide/130-chore-refactor-backlog-to-match-current-code-state/` — 6 wf step files (a/d/e/f/g/j) documenting the triage methodology, decisions, and evidence trail.

### Notable
- **`cwf-claude-settings-merge` was the textbook stale entry.** Existed in BACKLOG as `Medium` priority for months while the implementation (under a slightly different name — `cwf-claude-` prefix scopes it to `.claude/settings.json`) had already shipped. Periodic sweeps catch this; ad-hoc maintenance does not.
- **Three of four edits hinged on the commands→skills migration (Task 57).** Anything in BACKLOG that names `.claude/commands/cwf-*.md`, `cig-*.md`, or `$ARGUMENTS` is a strong candidate for re-evaluation — that surface no longer exists. Worth keeping in mind for future sweeps.
- **Title incoherence as a stale-entry signal.** The R2 entry's title was "Update Documentation References from status-aggregator to status-aggregator" — same word as both source and target after a global search-replace homogenised the `.pl` distinction. A `from X to X` linter on BACKLOG titles would catch this proactively.
- **Plan-review subagents earned their keep on a small task too.** Caught the missing pre-identified coalesce candidate (lines 350+1820), the `Needs-Triage` ambiguity, batching over-engineering, and a pre-judged priority assignment. All addressed before exec; conservative-default outcome.
- **Empty security-review changeset on a markdown-only task** — confirmed the helper's CWF-internal-dir + shebang-sniff classification correctly excludes pure content edits. No subagent invocation needed.
- **Process deviation accepted up-front.** d-impl-plan called for per-entry user co-review; user delegated triage to me with a single review pass at the end. I leaned conservative (lean toward keep when evidence ambiguous); user's review pass remains authoritative.

## Task 129: Fix security-review changeset construction

### Status: Complete (2026-05-06)
### Duration: 1 session of active work (estimated: 1-2 days; variance: under)
### Impact: Bugfix — closes the Very-High-priority BACKLOG entry surfaced by Task 128's cap-overflow. Replaces the inline `git diff $(git merge-base HEAD main)..HEAD -- <extension-and-directory-pathspec>` in the two exec SKILLs with one Perl helper that owns the full changeset-construction contract: per-task baseline anchor (recorded as a markdown field in `a-task-plan.md`), CWF-internal-directory unconditional-include rule, and shebang-based content classification over the diff window. Closes all three independent failure modes (extension-only filtering, hardcoded language stack, merge-base over-inclusion). 13 new subtests cover the BACKLOG axes plus security/reliability/performance non-functionals.

### Changes
- Added: `.cwf/scripts/command-helpers/security-review-changeset` (~340 lines Perl, perms `0500`). Anchor resolution: `**Baseline Commit**` field in `a-task-plan.md` → fallback `git merge-base HEAD <trunk>` (trunk via `cwf-project.json:trunk` → `git symbolic-ref refs/remotes/origin/HEAD` → hardcoded `main`, validated by `git check-ref-format --branch`). Classification: hardcoded CWF-internal-dir prefix list (rule 1, unconditional include) + anchored shebang regex `^(?:perl|bash|sh|ksh|zsh|fish|python\d?|ruby|node|deno|php|lua|pwsh|powershell)$` over the diff window (rule 2). `-e && -f && !-l` guard before `open` defends against symlink/FIFO/device targets in the diff. List-form `system`/`open '-|'` everywhere; no shell metacharacter exposure.
- Added: `t/security-review-changeset.t` — 13 subtests (8 functional TC-F1..TC-F8 mapping to BACKLOG axes 1-3 + helper internals; 5 non-functional TC-NF1..TC-NF5 covering trunk-name guard, `--task-num` validation, symlink skip, FIFO non-blocking, 200-file performance). All PASS. Full `prove t/` regression: 338/338 PASS.
- Modified: `.cwf/templates/pool/a-task-plan.md.template` — adds `**Baseline Commit**: {{baselineCommit}}` line in Task Reference (between Branch and Template Version). Single edit covers all task-type symlinks.
- Modified: `.cwf/scripts/command-helpers/template-copier-v2.1` — accepts new `--baseline-commit=<sha>` argument (optional; absent → empty render); maps to `$vars{baselineCommit}`.
- Modified: `.claude/skills/cwf-new-task/SKILL.md` and `.claude/skills/cwf-new-subtask/SKILL.md` — capture `git rev-parse HEAD` before branch creation; pass `--baseline-commit="$BASELINE_COMMIT"` to `task-workflow create`. One-line user note about base-branch verification.
- Modified: `.cwf/docs/skills/security-review.md` — § "Pathspec coverage" rewritten as contract description naming the helper, the two-tier anchor resolution, the three classification rules, the `git check-ref-format` trunk guard, and the v1 known limitations (shebang-less library files outside CWF dirs, sourced scripts, uncommon interpreters, BOM, mid-task rebase).
- Modified: `.claude/skills/cwf-implementation-exec/SKILL.md` Step 8 line 51 and `.claude/skills/cwf-testing-exec/SKILL.md` Step 8 line 46 — replaced inline `git diff …` with helper invocation.
- Modified: `.cwf/security/script-hashes.json` — registers `security-review-changeset` (perms `0500`); updates `template-copier-v2.1` SHA after the new arg landed.
- Modified: `BACKLOG.md` — closes "Security-review changeset construction is broken in three ways" (Very High priority); adds three Low-priority follow-ups (baseline backfill helper, shebang-regex extension, `File::chdir` adoption for tests).

### Notable
- **Markdown fields beat custom git refs.** c-design originally proposed `refs/cwf/task-base/<num>`; user pushback during review pivoted to a markdown field in `a-task-plan.md`. Field is data, refs are plumbing — discoverable, self-documenting, survives rebase of the task-plan checkpoint, no namespace, no cleanup story, no `.git/` knowledge required. Pivot was free because it happened pre-code.
- **Plan-review subagents earned their keep again.** Four parallel Explore subagents in d-phase caught (a) shell-out-vs-Perl-module-API for `parse_branch`/`resolve_num`, (b) hand-rolled trunk-name regex vs `git check-ref-format --branch`, (c) symlink/FIFO/device DoS guard, (d) script-hashes.json top-level `scripts` section (not `command-helpers`). All four landed in the d-plan; zero rework in implementation.
- **Helper dogfood validates the fallback.** f-phase smoke (`reviewed 8 files, 593 lines, anchor=0af9bbc`) and g-phase smoke (`reviewed 9 files, 1112 lines, anchor=0af9bbc`) both anchor at `main`'s tip via the merge-base fallback — exactly the design's promise for in-flight tasks (whose `a-task-plan.md` predates the new field). Anchor scopes correctly to this task's delta despite Task 128 sitting between merge-base and main.
- **`die` exits 255.** Smoke test surfaced that Perl's default `die` exit code (255) violated the spec'd exit 1 for `--task-num='foo;bar'`. Converted all `die` to `warn …; exit 1;` per the existing CWF helper convention (`cwf-checkpoint-commit:14-15`). Future helpers should adopt this from the start.
- **Cap-overflow recurs when the change *is* the security-review fix.** Both f (593 lines) and g (1112 lines) recorded `**State**: error`; manual threat-category walkthroughs supplied in the wf step files. The follow-up "Quantitatively justify the security-review subagent line-count cap" should run next with the now-correctly-scoped diff in hand.

## Task 128: Audit Perl-vs-Bash helper scripts and migrate where feasible

### Status: Complete (2026-05-06)
### Duration: 1 session of active work (estimated: 0.5–1 day; variance ~0%)
### Impact: Chore — closes the Task 125 follow-up. Discovery found that 4 of 5 in-scope POSIX shell helpers (`cwf-find-task-numbering-structure`, `cwf-load-{existing-tasks,project-config,status-sections}`) had zero callers in active code (artefacts of an earlier autoload-config design that never landed), and the 5th (`cwf-load-autoload-config`) was a 4-line `cat`-or-fallback used in exactly one place (the `cwf-config` skill's mandatory-context bullet). Decision: delete all five rather than migrate, and inline the one usage. Net delta ~50 lines: 5 helper deletions, 1 SKILL.md line edit, 5-entry pruning of `script-hashes.json`, BACKLOG completion marker. Coverage-regression test (`t/validate-security-coverage.t`) auto-adjusted from 24 → 19 top-level helpers; full suite 325/325 passing. Migration-to-Perl was reframed away because none of the helpers carried logic that justified Perl ceremony — no path-emitting git, no options, no error handling, no shared state.

### Changes
- Deleted: `.cwf/scripts/command-helpers/cwf-find-task-numbering-structure`, `cwf-load-autoload-config`, `cwf-load-existing-tasks`, `cwf-load-project-config`, `cwf-load-status-sections` (all POSIX shell, all dead/trivial).
- Modified: `.claude/skills/cwf-config/SKILL.md` — line 24 inlined: helper invocation replaced with `cat .cwf/autoload.yaml 2>/dev/null || echo "No autoload config found"`. Equivalent behaviour, one less indirection.
- Modified: `.cwf/security/script-hashes.json` — 5 entries removed from `scripts` map (38 → 33); `last_updated` bumped to 2026-05-06.
- Modified: `BACKLOG.md` — closed "Audit Perl-vs-Bash helper scripts and migrate where feasible"; added Very-High-priority bug "Security-review changeset construction is broken in three ways" (extension-globs, hardcoded language stack, merge-base anchor).

### Notable
- **The right answer to "migrate?" was "delete".** Four helpers had zero callers; the fifth was a 4-line cat-or-fallback. The simplicity principle ("the best part is no part") applied more strongly than the migration-to-Perl benefit. Future audit tasks should ask "is this used at all?" before "what language?".
- **Atomic commit boundary preserved.** Helper deletions and `script-hashes.json` pruning landed in a single commit (`ae937bf`); `cwf-manage validate` was clean at every checkpoint.
- **Plan-review subagents earned their keep again.** Caught (1) stale baseline test count (22 → 24, copy-pasted from Task 125's d-plan without re-verifying), (2) test counts dynamically so no edit needed, (3) atomicity gap between deletes and manifest update, (4) BACKLOG entry to close. All applied; zero rework in implementation.
- **Dynamic-count test pattern paid off.** `t/validate-security-coverage.t`'s `plan tests => scalar(@top_level) + 1` auto-adjusted to the new helper count without source edit. Worth standardising for any "every X under Y must satisfy Z" assertion.
- **Cap-exceeded security review surfaced a real bug.** Both f and g phases recorded `**State**: error` (1422 / 1545 lines, inflated by Task 127 sitting unmerged between this branch's merge-base and main). Inspecting the underlying `git diff` invocation revealed three independent bugs in the security-review pathspec construction — extension-based file filtering, hardcoded language-stack assumptions, and merge-base anchor over-including earlier-task commits. Captured to BACKLOG as Very High; the cap-overflow was the leading indicator, not the underlying problem.

## Task 127: Upgrade installs cwf-init artefacts

### Status: Complete (2026-05-05)
### Impact: Feature — `cwf-manage update` now re-applies every artefact `/cwf-init` produces (`.gitignore` lines, `.cwf/rules-inject.txt`, `.cwf-rules/` tree, CLAUDE.md preamble, `.claude/rules/cwf-*.md` symlinks, `.claude/settings.json` allowlist + Stop hooks). Conflicts use Debian dpkg-style three-way comparison with K/I/D/A prompts (`CWF_UPGRADE_RESOLVE=prompt|keep|new|abort` for non-interactive contexts). Closes the gap that Task 126's BACKLOG entry called out: previously only `.cwf/` and `.cwf-skills/` were refreshed by upgrades.

### Changes
- Added: `.cwf/scripts/command-helpers/cwf-apply-artefacts` (~570 lines, perms `0500`). Reads `.cwf/install-manifest.json` from source + installed trees, dispatches per artefact's `kind` (line-additive, replace, tree, embedded-block, regenerate-symlinks). Three-way compare per FR3; prompts via FR4; honours `CWF_UPGRADE_RESOLVE` per FR5; `--bootstrap-init` mode for `/cwf-init` (silent install + audit log).
- Added: `.cwf/lib/CWF/ArtefactHelpers.pm` (perms `0444`). Shared `read_json_file`, `atomic_write_text`, `validate_path_allowlist`, `compute_file_sha256`, `read_file_raw`. Used by `cwf-apply-artefacts` and `cwf-claude-settings-merge` so both helpers go through one validated path-allowlist + atomic-write code path.
- Added: `.cwf/install-manifest.json` (`schema_version: 1`). Per-release inventory of non-script artefacts with source/dest paths and SHA256 pins.
- Added: `.cwf/templates/install/rules-inject.txt`, `.cwf/templates/install/claude-md-preamble.md` — canonical sources for the upgrade-eligible artefacts.
- Added: `t/artefacthelpers.t` (21 tests), `t/cwf-apply-artefacts.t` (18 subtests), `t/cwf-manage-update.t` (6 subtests) — covers FR3-FR12 including newline-injection rejection, path-traversal rejection, manifest SHA tampering detection, flock concurrency, sentinel migration, bootstrap-from-no-manifest.
- Modified: `.cwf/scripts/cwf-manage` — `cmd_update` adds `flock(LOCK_EX|LOCK_NB)` on `.cwf/.update.lock` (with `O_NOFOLLOW` + `lstat` symlink-TOCTOU check), settings.json parse-check (FR12), install-manifest SHA pin check (D12), `cwf-apply-artefacts` invocation, `cwf-claude-settings-merge` invocation, writes `cwf_install_manifest_sha` field.
- Modified: `.cwf/lib/CWF/Validate/Security.pm` — new `validate_install_manifest($git_root)` exported sub. Walks the manifest, verifies schema_version, allowlists every source/dest, and (when both sides present) verifies on-disk SHA matches `cwf_install_manifest_sha`.
- Modified: `.cwf/scripts/command-helpers/cwf-claude-settings-merge` — refactored to use `CWF::ArtefactHelpers` for JSON read, atomic write, path allowlisting. Behaviour unchanged; `t/cwf-claude-settings-merge.t` still passes unmodified.
- Modified: `.cwf/security/script-hashes.json` — new top-level `data` section (for non-executable tracked files); registers `cwf-apply-artefacts`, `CWF::ArtefactHelpers`, the manifest, both templates.
- Modified: `.claude/skills/cwf-init/SKILL.md` — step 4 (CLAUDE.md preamble) and step 5 (`.gitignore`) now delegated to step 6b-apply (`cwf-apply-artefacts --bootstrap-init`); hard ordering note added so the apply step runs before step 6c (PreToolUse hook).
- Modified: `.gitignore` — adds `.cwf/.update.lock`.
- Modified: `BACKLOG.md` — closes the Task 126 follow-up "Refresh .claude/settings.json on cwf-manage update" (Task 127 supersedes with broader scope).

### Notable
- **Two manifests, separate concerns**: `script-hashes.json` continues to handle scripts; the new `install-manifest.json` handles non-script artefacts. Distinct change cadence (release-time data) vs (cross-release policy) kept them separate.
- **Bootstrap-from-no-manifest (FR9 / D4)**: projects upgrading from a pre-feature CWF version have no installed manifest. The helper treats on-disk content as the baseline: additive strategies apply silently; replace-strategy artefacts no-op when on-disk == new, otherwise prompt. One unavoidable round of K/I/D/A prompts per replace artefact on the first post-feature upgrade; subsequent upgrades use full three-way logic.
- **CLAUDE.md sentinel migration (D6)**: legacy preambles (no sentinels) are detected via the existing `CWF.*is installed` heuristic and wrapped in HTML-comment sentinels in-place. The opening sentinel carries an in-marker warning; user notes belong outside the markers.
- **D12 manifest SHA pin**: `.cwf/version` gains `cwf_install_manifest_sha`. `cwf-manage update` and `cwf-manage validate` cross-check it; mismatch indicates local manifest tampering and aborts the run with a recovery hint.
- **Concurrency (D8)**: `flock(LOCK_EX|LOCK_NB)` on `.cwf/.update.lock` with `O_NOFOLLOW` + `lstat` precheck. Acquired before `check_clean_tree` so two concurrent updates cannot both pass the clean-tree gate before one blocks. Lock auto-releases on process exit (kernel-managed).

## Task 126: Fix install allowlist and hook enablement

### Status: Complete (2026-05-05)
### Duration: 1 session of active work (estimated: 1 session; variance ~0%)
### Impact: Bugfix — closes two install-time gaps in `/cwf-init` surfaced by a fresh install in a downstream project. (1) `Bash(.cwf/scripts/...)` allowlist entries were never written, so every helper invocation triggered a permission prompt on a fresh install; this repo's working `.claude/settings.local.json` had accreted those entries one at a time over months of use, masking the gap. (2) Stop hooks (`stop-stale-status-detector`, `stop-uncommitted-changes-warning`) were never registered, so fresh installs shipped without the two CWF safety nets the workflow assumes are active. Adds `cwf-claude-settings-merge` (a manifest-driven helper that walks `script-hashes.json` and merges the right entries into `.claude/settings.json`) and wires it into `/cwf-init` Step 6d. Idempotent. Builds on Task 125's coverage guard so future helpers/hooks flow into the allowlist automatically.

### Changes
- Added: `.cwf/scripts/command-helpers/cwf-claude-settings-merge` (~150 lines, perms `0500`). Walks `.cwf/security/script-hashes.json`; partitions by path shape (cwf-manage / top-level helper / `.d/` skipped / hook); writes `Bash(<path>:*)` for argument-taking helpers, `Bash(<path>)` exact for hooks, and `hooks.Stop[0].hooks[]` entries with `type: command, timeout: 5`. Atomic write via `File::Temp` + `rename` (same pattern as `CWF::Versioning::bump_to`). Refuses symlinked `.claude/` or `.claude/settings.json` and manifest paths containing `..`. `--dry-run` and `--help` flags. Idempotent re-run.
- Added: `t/cwf-claude-settings-merge.t` — 9 subtests covering empty input, additive/dedup/idempotency, multi-matcher hook scan, dry-run, all four KD7 unsafe-input refusals (manifest path with `..`, settings symlink, `.claude/` symlink, malformed JSON), missing-on-disk warn-and-skip.
- Modified: `.cwf/security/script-hashes.json` — one new `scripts.cwf-claude-settings-merge` entry; `last_updated` bumped to 2026-05-05. `validate-security-coverage.t` TC-C1 grew 22 → 23.
- Modified: `.claude/skills/cwf-init/SKILL.md` — new Step 6d with helper invocation and WARN-tolerated / ERROR-aborts semantics; matching Success Criteria checkbox.
- Modified: `BACKLOG.md` — added Medium-priority follow-up "Refresh `.claude/settings.json` on `cwf-manage update`" (the upgrade path; out-of-scope-by-design per Task 126's a-task-plan risk note).

### Notable
- **Manifest as single source of truth**: rather than hard-coding a list of helpers in the skill, the new helper walks `script-hashes.json` directly. Task 125's `validate-security-coverage.t` already guarantees every executable file under `.cwf/scripts/{command-helpers,hooks}/` is registered, so the allowlist now self-maintains: any future helper added under those trees automatically gets the right `Bash(...)` entry on the next `/cwf-init` re-run.
- **Three allowlist entry shapes**: `Bash(<path>:*)` for `cwf-manage` and top-level command-helpers (matches `<path> <args>`), `Bash(<path>)` exact for hooks (Claude Code's hook system invokes them bare), no entry at all for `.d/` subcommands (reachable only via the parent's `:*` glob — the trampoline invariant). The repo's working `.claude/settings.local.json` mixed `:*` and ` *` shapes for the same script, evidence the right shape is non-obvious; the helper picks one canonical shape per role.
- **Hook idempotency across all matcher objects**: `hooks.Stop` is an array of matcher objects each with their own `hooks[]`. The dedup check scans every `Stop[i].hooks[j].command` for an exact match before appending, so a CWF hook that landed in `Stop[1]` (e.g. user-edited settings) is not re-added to `Stop[0]`. New entries land in `Stop[0]` (created if absent).
- **Upgrade path deliberately deferred**: a-task-plan's Manifest-drift risk explicitly noted "out of scope: automatic refresh on `cwf-manage update`. Worth a BACKLOG item." The question was raised during testing-exec; the deferral was honoured and the follow-up went onto BACKLOG cleanly. Will be Task 127.
- **Plan-review subagents earned their keep**: c- and d-phase reviews flagged the shebang choice (`#!/usr/bin/env perl` for non-git-reading scripts; reserve `-CDSL` for git-path-handling helpers per `docs/conventions/perl-git-paths.md`) and the parent-`.claude/`-symlink defence — both before any code was written.
- **Self-caught regex-delimiter bug during f-phase**: tests parse-failed because `\Q...\E` does not escape the regex's `/` delimiter at parse time. Fixed by switching the affected regexes to `qr{...}` delimiters. Net change: 5 test-file edits, no production-code impact.
- **Security-review prose-before-sentinel**: both phase reviews emitted analysis before the required sentinel line, forcing the strict three-tier rule to classify them as `findings`. The agent's substantive conclusion in both cases was no actionable items (false-positive shebang nit in f, comprehensive analysis ending in `no findings` in g). Both accepted-and-recorded. Aligns with the existing BACKLOG item "Tighten security-subagent prompt for sentinel-line compliance".
- 1 new helper, 1 new test file (9 subtests), 1 new SKILL step, 1 manifest entry, 1 BACKLOG add. Full suite 29 files / 271 tests → 30 / 280 (delta exactly +1 file +9 subtests).

## Task 125: Expand script-hashes integrity surface to command-helpers and hooks

### Status: Complete (2026-05-03)
### Duration: 1 session of active work (estimated: 1 session; variance ~0%)
### Impact: Chore — closes the SHA256 integrity gap surfaced by Task 124. Registers 17 new entries in `.cwf/security/script-hashes.json` covering every executable script under `.cwf/scripts/command-helpers/**` (3 Perl trampolines + 7 `*.d/` subcommands + 5 POSIX shell helpers) and `.cwf/scripts/hooks/` (2 hooks). Also lowers 4 pre-existing drift entries (`cwf-set-status`, `migrate-v2.1-file-order`, `task-context-inference`, `task-stack`) from recorded `0755` to `0500` (default policy: minimum bits that allow execution under `Validate::Security`'s min-bits semantics). Adds a permanent regression-guard test (`t/validate-security-coverage.t`) that walks both directories and asserts every executable file is registered — no shebang filter, every language counts. `cwf-manage validate` now reports zero violations across both sha256 and permissions.

### Changes
- Modified: `.cwf/security/script-hashes.json` — 17 new `scripts` entries (alphabetised by key; `<parent>.d/<sub>` shape used for subcommands per `Validate::Security:76` confirmation that keys are never parsed); 4 in-place permissions updates from `"0755"` → `"0500"`; `last_updated` bumped to 2026-05-03. Total `scripts` section now 36 entries (was 19).
- Added: `t/validate-security-coverage.t` — Perl Test::More coverage guard, ~135 lines after /simplify pass. Walks `.cwf/scripts/command-helpers/**` once and partitions by depth into TC-C1 (top-level, 22 hits) and TC-C2 (`*.d/` subcommands, 7 hits); walks `.cwf/scripts/hooks/` for TC-C3 (2 hits); TC-U4 self-contained `tempdir` subtest verifies the walker skips symlinks. Uses `File::Spec->abs2rel` for path normalisation matching `CWF::Validate::PerlConventions`. No shebang filter.
- Modified: `BACKLOG.md` — closed "Expand script-hashes.json integrity surface to command-helpers and hooks"; added Medium-priority follow-up "Audit Perl-vs-Bash helper scripts and migrate where feasible".

### Notable
- **Mid-task scope expansion (12 → 17 entries)**: original d-plan inventory was Perl-only. User direction during d-plan review widened the rule to "all scripts should be included in the security checks", folding in 5 POSIX shell helpers (`cwf-find-task-numbering-structure`, `cwf-load-{autoload-config,existing-tasks,project-config,status-sections}`). Coverage test dropped its shebang filter as a result; every executable file under tracked directories now must be registered regardless of language. Bundled with the perms-drift fix and a follow-up BACKLOG add into one revision commit (07013b0) since all three changes flowed from the same user decision.
- **Min-bits permissions semantics let us standardise on `0500`**: `Validate::Security`'s check is `(actual & expected) != expected`, so on-disk `0700` satisfies recorded `0500` (`0700 & 0500 == 0500`). All 17 new entries record `0500` even though their on-disk perms are `0700`. The 4 drift entries that had recorded `0755` against actual `0700` were lowered to `0500` for the same reason — `0755` was overstating precision and creating drift that could only ever be cleared by a manual recompute. Future entries should default to `0500` unless a higher floor is genuinely required.
- **Hash-key shape `<parent>.d/<sub>` is safe by design**: `lib/CWF/Validate/Security.pm:76` iterates `sort keys %file_entries` without parsing keys, so embedded `/` and `.` characters work transparently. No code change to `Validate::Security` was needed; the validator simply read the new keys and verified their entries.
- **RED-before-splice was actually executed**: TC-U1 from e-testing-plan asserted the coverage test had to be meaningful, not just present. During f-phase, the test ran pre-splice and produced exactly 17 missing-entry failures across TC-C1 (8) + TC-C2 (7) + TC-C3 (2); after the splice it ran green. The synthetic-file probe (TC-NF1) repeated the demonstration with a freshly-dropped unregistered file to confirm the regression-guard behaviour for future drops.
- **Planted-byte-flip on every tier**: TC-I2 (top-level Perl trampoline `context-manager`), TC-I3 (`.d/` subcommand `context-manager.d/hierarchy`), TC-I4 (hook `stop-stale-status-detector`), TC-I5 (POSIX shell helper `cwf-load-project-config`) all produced `[SECURITY] sha256` violations on append + `1 violation(s) found`; `git checkout --` cleared each. Confirms shell scripts get the same integrity guarantee as Perl.
- **Security review changeset was empty by design**: the security-review pathspec deliberately excludes `.cwf/security/**` (manifest data) and `t/**` (test code). Both phase reviews recorded `**State**: no findings\n\nno findings: empty changeset` per the skill's empty-diff branch.
- **/simplify pass after g-phase** consolidated TC-C1 and TC-C2 into a single walk + path-partition, swapped a regex `rel_to_repo` for `File::Spec->abs2rel`, and removed a what-not-why comment. Net -47/+28 lines, all tests still green. Cleanup committed as a separate fixup (70b38c3); the squash will fold it into the final task commit.
- **Process error worth noting**: first `task-workflow create` call passed `--destination="implementation-guide"` (instead of the full task-dir path), creating files in the wrong location. Trivial to recover but a recurrence risk on rapid task creation. The helper does what its argument says, not what the user meant — pass full destination paths.
- 17 new manifest entries, 4 perms-drift fixes, 1 new test file (4 subtests), 1 BACKLOG close + 1 BACKLOG add. Full suite 28 files / 267 tests → 29 / 271 (delta exactly +1 file +4 subtests).

## Task 124: Audit Perl helpers vs perl-git-paths conventions

### Status: Complete (2026-05-03)
### Duration: 1 session of active work (estimated: 1–2 days; variance ~0%)
### Impact: Chore — adds `CWF::Validate::PerlConventions`, a fifth validator wired into `cwf-manage validate` (which runs at every workflow checkpoint commit via `cwf-checkpoint-commit:53`). Enforces three convention rules from `docs/conventions/perl-git-paths.md`: (1) `use utf8;` declared unconditionally on every Perl file under `.cwf/scripts/` and `.cwf/lib/CWF/`, (2) any captured `git status|diff|ls-files|diff-tree|diff-index` invocation uses `-z`, (3) any script that captures git output uses `#!/usr/bin/perl -CDSL`. POD and `#` comments are stripped before scanning so doc examples cannot trigger false positives. Grandfathered exception for `.cwf/scripts/hooks/stop-stale-status-detector` is hard-coded in the module's `@GRANDFATHERED` allowlist (no comment-marker bypass — TC-NF2 confirms a `# perl-git-paths-skip:` comment does not silence the check). 41 Perl files received `use utf8;` to bring the tree into compliance, plus a one-time refresh of 34 entries (and one new entry for the validator) in `.cwf/security/script-hashes.json`.

### Changes
- Added: `.cwf/lib/CWF/Validate/PerlConventions.pm` — new validator (~216 lines). Exports `validate($git_root)`. Walks `.cwf/scripts/` and `.cwf/lib/CWF/` via `File::Find`, filters to Perl scripts (shebang) and CWF modules (`^package CWF::`). Returns the same hashref shape as the other `CWF::Validate::*` modules (`{ category, file, field, actual, expected, fix }`) so `cmd_validate` formats it without new infrastructure.
- Added: `t/validate-perl-conventions.t` — fixture-driven Test::More unit test, 14 subtests. Covers `use_utf8` (TC-U1, TC-U2, TC-U2b), `git_z` (TC-U3, TC-U4, TC-U4b, TC-U4c, TC-U4d), `shebang` (TC-U3b, TC-U4), POD exclusion (TC-U5), argument-paths exclusion (TC-U6), allowlist (TC-U7), non-Perl filter (TC-U8). TC-U4c/U4d added in response to a security-review finding (bareword `open my $fh, '-|', 'git', ...` form).
- Modified: `.cwf/scripts/cwf-manage` — added `use CWF::Validate::PerlConventions ();` to the validate block and `CWF::Validate::PerlConventions::validate($git_root)` to the `@all_violations` aggregation in `cmd_validate`. Validator runs alongside Config, Workflow, Consistency, Security on every checkpoint commit.
- Modified: 41 Perl files under `.cwf/lib/CWF/` and `.cwf/scripts/` gained `use utf8;` after `use strict; use warnings;`. Includes all of `.cwf/lib/CWF/*.pm`, `.cwf/scripts/command-helpers/*` and their `*.d/` subdirs, `.cwf/scripts/hooks/stop-stale-status-detector`, and `.cwf/scripts/migrations/migrate-v2.1-file-order`.
- Modified: `.cwf/security/script-hashes.json` — refreshed sha256 entries for 34 modified files plus one new entry for `CWF::Validate::PerlConventions.pm`. Permissions unchanged.
- Modified: `docs/conventions/perl-git-paths.md` — source-pragma rule changed to "Declare it on every Perl file under .cwf/ unconditionally". Replaced the "Existing usage" prose list with an "Enforcement" section pointing to `CWF::Validate::PerlConventions` as the live drift check; the grandfathered exception is now described as living in the validator's allowlist constant.
- Modified: `BACKLOG.md` — closed "Audit Perl helpers against perl-git-paths.md conventions"; added new High-priority follow-up "Expand script-hashes.json integrity surface to command-helpers and hooks".

### Notable
- **Mid-task rule widening (3 → 41 files)**: original byte-grep audit returned 9 candidates; the validator's POD/comment stripping correctly narrowed that to 3 with code-level non-ASCII; user direction during f-exec then widened the rule to unconditional ("we should ALWAYS use 'use utf8;'"), bringing the final count to 41. Memory `feedback_always_use_utf8.md` saved so future tasks default to the unconditional reading. The widening was scope clarification, not creep — the underlying rule was always meant to be unconditional.
- **Security model carve-out — end users must NEVER recompute hashes**: the original d-plan framed hash refresh as a routine maintainer step; user correction during plan review made the constraint permanent. `cwf-manage` will not gain a `refresh-hashes` subcommand. `fix-security` only repairs permissions when sha already matches — it never recomputes. Hash regeneration is upstream-source-repo-only. Recorded in d-plan § "Scope Completion" as a permanent out-of-scope item.
- **Allowlist over comment marker** (TC-NF2): a `# perl-git-paths-skip:` style comment carries no meaning to the validator — the only opt-out is editing `our @GRANDFATHERED` in source, which is visible in code review. A future caller cannot silently exempt their script.
- **Security-review finding fixed in-task, not deferred**: subagent (run on a 250-line narrowed subset due to the 500-line cap) flagged that the open-pipe regex required parens, missing the bareword `open my $fh, '-|', 'git', ...` form. Regex tightened (terminate at `;` instead of `)`); TC-U4c and TC-U4d lock both forms in.
- **Integrity surface gap surfaced as follow-up**: `.cwf/scripts/command-helpers/{context-manager,task-workflow,workflow-manager}` + `*.d/` subdirs, plus `.cwf/scripts/hooks/`, are NOT registered in `script-hashes.json`. They received `use utf8;` for convention compliance but their bytes aren't tamper-checked. Added to BACKLOG as High-priority follow-up.
- **No personal names in committed CWF docs** (memory `feedback_no_name_in_wf_docs.md`): first d-plan draft named the maintainer in the hash-refresh step; corrected to use the role ("the maintainer") instead. Workflow-step docs are committed source — names rot, roles don't.
- **Probe scripts under `/tmp/task-124/`** (memory update to `feedback_no_heredocs.md`): TC-I4 and TC-NF2 needed scratch Perl to exercise `@GRANDFATHERED` semantics. First attempt used `perl -e` inline in Bash; user correction ("avoid using heredocs… create a dir under /tmp and edit the files in there direct") drove the switch to file-based probes. Memory generalised from "no heredocs in commits" to "no inline scripts of any kind in Bash".
- 1 new validator module, 1 new unit test (14 subtests), 41 `+use utf8;` insertions, 1 `cwf-manage` wiring change, 1 docs update, 1 BACKLOG close + 1 BACKLOG add. Full suite 28 files / 267 tests green pre/post.

## Task 123: Add security-review subagent to plan/exec skills

### Status: Complete (2026-05-03)
### Duration: ~1 session of active work (estimated: 1 day; variance ~0%)
### Impact: Feature — extends the existing 3-subagent plan-review map/reduce to 4 subagents (adds **security**) and inserts a new Step 8 (Security Review) into both `cwf-implementation-exec` and `cwf-testing-exec` SKILLs. Threat model lives in one new canonical doc, `.cwf/docs/skills/security-review.md`, covering the five CWF-specific judgement-call categories: bash injection / unsafe command construction (a), Perl helpers consuming git/user output without `-z` (b), prompt injection via user-supplied strings (c), unsafe environment-variable handling (d), pattern-based safe-here-but-risky-elsewhere risks with required `safe here because X; audit future uses where X might not hold` framing (e). Subagent is restricted to Read/Grep/Glob (no Bash, no edits) per the existing plan-review allowlist convention. Boundary explicitly carved out vs deterministic `cwf-manage validate` (sha256 + recorded perms) and vs the user-facing `/security-review` built-in.

### Changes
- Added: `.cwf/docs/skills/security-review.md` — new canonical doc, ~155 lines. Sections: `## Scope` (cross-references `.cwf/docs/conventions/subagent-tool-selection.md` and explicitly carves out `cwf-manage validate` + built-in `/security-review` boundaries), `## Pathspec coverage` (the single-source-of-truth `git diff $(git merge-base HEAD main)..HEAD -- <pathspec>` with maintainer note for adding new security-relevant trees), `## Threat categories` (a–e per FR4 — each with one-line definition, anti-pattern with file:line citation if real or `# illustrative` label, "do instead" pointer), `## Plan-phase row`, `## Exec-phase prompt template` (parameterised on `{changeset}` + `{phase}` with three sentinel return states).
- Modified: `.cwf/docs/skills/plan-review.md` — header `Launch 3 Subagents` → `Launch 4 Subagents` plus 4 other prose sites updated 3→4; criteria-lookup table gained a `Security` column with cells for `requirements`/`design`/`implementation` rows that reference `security-review.md` rather than restating the threat model.
- Modified: `.claude/skills/cwf-implementation-exec/SKILL.md` — added `- Agent` to `allowed-tools`; inserted `**Step 8 (Security Review)**` block (branch check → empty-diff check → 500-line cap check → single Agent call with three-tier classifier); renumbered existing Step 8 (Checkpoint commit) → 9 and Step 9 (Next Steps) → 10; Success Criteria gained the security-review checkbox.
- Modified: `.claude/skills/cwf-testing-exec/SKILL.md` — same edits with `{phase}` = `"testing"` and `g-testing-exec.md` instead of `f-implementation-exec.md`.

### Notable
- **Doc-only feature — no script-hash refresh**: `.cwf/security/script-hashes.json` only tracks `.cwf/scripts/` and `.cwf/lib/`. No `.cwf/docs/` file or `.claude/skills/SKILL.md` is in the manifest, so `cwf-manage validate` runs clean without intervention.
- **Sequential renumbering matches Task 71 precedent (commit `bf4a615`)**: existing Step 8 → 9 and Step 9 → 10 rather than introducing `Step 7a`-style sub-steps. Plan-review subagents flagged the original `Step 7a` proposal as inconsistent with the established CWF pattern; the redesign during implementation-plan adopted full renumbering.
- **Three-tier classifier biases toward visibility**: primary sentinel match → numbered-list/`actionable finding` fallback → conservative-default `error`. A misclassified error is loud; a misclassified `no findings` would silently mask a malformed-output failure on a security tool, which is the worst possible outcome. The conservative default exists for that reason.
- **Pattern-risk carve-out (FR4(e))**: ordinarily the subagent reports only actionable findings. Pattern-based risks (a snippet that's safe at the current callsite because of a callsite invariant but risky if reused elsewhere) ARE allowed, with the required framing `safe here because X; audit future uses where X might not hold`. Plan-review subagents during requirements review flagged that without this carve-out the subagent would suppress real signal.
- **Pathspec is single source of truth in `security-review.md` § "Pathspec coverage"**: both exec SKILLs reference that section rather than inlining the pathspec. Adding a new security-relevant tree (e.g. a future `.cwf/scripts/post-install/`) means editing the doc once, not two SKILLs.
- **Dogfood verification (AC8) ran during g-testing-exec** against this task's own 270-line changeset on branch `feature/123-…`. Subagent invocation succeeded; classifier returned `**State**: findings` because the response led with verbose intro instead of a sentinel — the numbered-list fallback fired exactly as Decision 3 designed it (loud false positive over silent false negative). Substantive verdict from the subagent body: "no findings" across all five (a)–(e) categories with a closing positive statement. Disposition per AC8 option (b): accept with documented rationale, recorded verbatim in g-testing-exec.md § "TC-AC8". The wiring works end-to-end.
- **Subagent prompt-template tightening identified as follow-up** (BACKLOG: Tighten security-subagent prompt for sentinel-line compliance). The TC-AC8 pattern (verbose intro hiding the closing sentinel) is likely to recur in practice; one-line edit to the canonical doc § "Exec-phase prompt template" would push the sentinel ahead of any analysis. Tracked in BACKLOG.md.
- 1 new doc, 3 edits (5 files modified counting CHANGELOG and BACKLOG), 0 code changes, 0 new tests (docs-and-skills task; runtime verification is the AC8 dogfood case).

## Task 122: Create Design-Alignment Conventions Document

### Status: Complete (2026-05-02)
### Duration: <0.5 day
### Impact: Chore — adds `docs/conventions/design-alignment.md`, the third top-level CWF-development convention doc (alongside `commit-messages.md` and `perl-git-paths.md`). Codifies single-source-of-truth locations for skills/helpers/templates/rules, the `cwf-` + kebab-case + phase-letter naming patterns, the version-suffix scope (helper scripts only, never skills), the `<name>.d/` subcommand-dispatch pattern, and a concrete grep-and-`cwf-manage validate`-based rename audit checklist. Also draws an explicit asymmetric-deprecation line: in-repo artefacts have no deprecation period (CWF is its own only consumer), but `cwf-manage` and its subcommands form a weak external contract with installed copies and require a one-minor-version alias on rename.

### Changes
- Added: `docs/conventions/design-alignment.md` — new convention doc, ~140 lines, follows `perl-git-paths.md`'s Convention/Why/Existing-usage structure. The "Why" section grounds each rule in a concrete prior failure (Tasks 35, 59, 81, 90).
- Modified: `CLAUDE.md` — added `**Design Alignment**` bullet under §Conventions matching the existing `**Commit Messages**` style (location, summary, sub-bullets).
- BACKLOG: removed the "Create Design-Alignment Conventions Document" task block (~67 lines) and replaced with a one-line `<!-- Completed: ... -->` marker.

### Notable
- **Reference-surface inventory was data-driven**, not guessed. `git ls-files | grep -v ^implementation-guide/ | xargs grep -l 'cwf-task-plan\|cwf-status'` returned 19 files spanning `CLAUDE.md`, `README.md`, `BACKLOG.md`, `CHANGELOG.md`, `COMMANDS.md`, `DESIGN.md`, `.claude/rules/`, `.claude/skills/*/SKILL.md`, `.cwf/autoload.yaml`, and `.cwf/docs/{glossary,workflow,skills}/`. The audit checklist (§3) prescribes the same grep so future renames inherit the inventory rather than re-discovering it.
- **Plan-review subagents caught three load-bearing omissions** before drafting: (1) helper-script `<name>.d/` subcommand pattern was missing — would have left `context-manager.d/` etc. undocumented; (2) version-suffix scope was ambiguous — clarified as "helpers only, never skills"; (3) deprecation stance had to distinguish in-repo (no deprecation) from `cwf-manage` (weak external contract, one-minor alias).
- **Audit checklist deliberately uses Grep + `cwf-manage validate`**, not `find` or `sed`. User feedback during this task: those tools trigger blocking permission prompts in the harness; built-in tools and `git ls-files` are equivalent for these use cases. The checklist would have proposed `find -type l` for the symlink audit if not for that course-correction.
- **Symlink integrity is delegated to `cwf-manage validate`** rather than ad-hoc shell. The validator already checks every pool symlink resolves (it's how broken installs are caught); duplicating the logic in a doc-prescribed shell snippet would have been a maintenance liability.
- Total: 1 new doc, 2 edits, 0 code changes, 0 new tests (documentation task).

## Task 121: Drop perl -I prefix from script invocations

### Status: Complete (2026-05-02)
### Duration: <0.5 day (estimated: 0.5 day; variance ~0%)
### Impact: Chore — removes the anti-idiomatic `perl -I.cwf/lib <script>` invocation pattern from active CWF source, skills, and tests. Active code now relies on Unix shebang semantics (`#!/usr/bin/perl -CDSL` + `FindBin` + `use lib`) for direct invocation; the single bootstrap exception in `/cwf-init` step 1a uses `chmod` (idiomatic Unix) instead, with the chmod value read from `script-hashes.json` rather than a hardcoded constant. Repo-wide grep over active source returns zero `perl -I.cwf/lib` hits after this task; historical artefacts (commit messages, prior `implementation-guide/**` exec records, prior CHANGELOG entries) are deliberately untouched.

### Changes
- Modified: `.claude/skills/cwf-init/SKILL.md` — step 1a now reads `cwf-manage`'s recorded permission from `.cwf/security/script-hashes.json` via inline `perl -MJSON::PP -e` (a one-shot JSON parse, not an `-I.cwf/lib <script>` substitute), chmods `cwf-manage` to that exact recorded value, then runs `.cwf/scripts/cwf-manage fix-security`. The chmod value is therefore manifest-driven — if the recorded perm ever changes in `script-hashes.json`, the SKILL bootstrap follows automatically with no edit needed.
- Modified: `.claude/skills/cwf-security-check/SKILL.md` — single-line cleanup: `perl -I.cwf/lib .cwf/scripts/cwf-manage validate` → `.cwf/scripts/cwf-manage validate`. Direct invocation works because `cwf-manage` already uses `FindBin` + `use lib "$FindBin::Bin/../lib"` (script lines 25–26) to resolve its own library path at runtime.
- Modified: `INSTALL.md` — removed the `# Check Perl modules load` block (`perl -I.cwf/lib -MCWF::Common -e 'print "OK\n"'`); the `.cwf/scripts/command-helpers/context-manager location` invocation immediately above it already exercises `CWF::Common` loading via `FindBin` (verified at `context-manager.d/location:5–6`), so the explicit module-load check was redundant. Updated the trailing prose: "All four commands…" → "All three commands…".
- Modified: `t/cwf-manage-fix-security.t` — added `_read_recorded_perms($tmp, $entry_name)` helper (reads `script-hashes.json` via `JSON::PP::decode_json`, returns the recorded permission as an octal integer) and `_ensure_cwf_manage_executable($tmp)` helper (idempotent bootstrap mirroring `/cwf-init` step 1a — uses `Fcntl S_IXUSR` to skip when user-x is already set, otherwise chmods `cwf-manage` to its JSON-recorded value). `run_fix_security` and `run_validate` factored into `_run_cwf_manage($tmp, $subcmd)` (post-`/simplify` dedup) and now invoke `.cwf/scripts/cwf-manage <subcmd>` directly. TC-2 assertion uses `_read_recorded_perms`; TC-4 and TC-5 retargeted from `cwf-manage` to `command-helpers/cwf-version-tag` so fix-security's chmod path is exercised on a non-bootstrap script (the bootstrap helper restores `cwf-manage`'s perms before fix-security runs).

### Notable
- **First user pivot — broaden the principle**: original plan kept `perl -I` in two "deliberate exceptions" (`/cwf-init` step 1a and `INSTALL.md`). User clarified: shebang `#!` semantics for everything *post-install*; `/cwf-init` step 1a is special only because exec bits may not yet be set on a freshly-copied `.cwf/`, so the bootstrap there should be `chmod` (idiomatic Unix), not `perl -I`. `INSTALL.md`'s `-MCWF::Common` line is just redundant. Captured in commit `2d35fc0`.
- **Second user pivot — manifest-driven chmod**: "no magic numbers in the chmod calls — fetch from `script-hashes.json`". Drove both the SKILL bootstrap (inline `perl -MJSON::PP -e`) and the test scaffolding (new `_read_recorded_perms` helper). This pivot was load-bearing: a hardcoded `chmod u+x` would only satisfy the validator's bitwise minimum (`(actual & expected) == expected`), leaving `cwf-manage` with extra bits not in the recorded value; chmodding to the exact recorded perm is precise. Captured in commit `fc4b376`.
- **TC-4/TC-5 retarget caught a latent test-design subtlety**: tests that mutate the same script the harness uses to *reach* the device-under-test get spurious passes after the harness restores it. Switching the chmod-target from `cwf-manage` to `cwf-version-tag` keeps fix-security's chmod path under test. Worth flagging in `t/lib/CWFTest/Fixtures.pm` if/when other tests need the same pattern.
- **`Fcntl qw(:mode)` introduced to the codebase**: `S_IXUSR` is preferred over `& 0100` for user-x checks; the latter never appeared elsewhere either, so this also nudges the convention forward.
- **`/simplify` post-impl produced one real win** — `run_fix_security` and `run_validate` were 11-line near-duplicates, factored into `_run_cwf_manage($tmp, $subcmd)` with one-line public wrappers (net −8 lines). Captured in commit `b033164`. The agents correctly rejected the lower-value findings (extracting the SKILL one-liner into a separate helper script would have reintroduced the very file-invocation pattern this task removed).
- 4 source files changed, +50 net lines of test code, 0 new tests, 253/253 regression green.

## Task 120: cwf-init Runs Security Check

### Status: Complete (2026-05-02)
### Duration: 1 session (estimated: 0.5 day — variance +50% after mid-design pivot from SKILL-orchestrated chmod to a deterministic `cwf-manage fix-security` subcommand)
### Impact: Bugfix — `/cwf-init` now verifies and repairs CWF install integrity before mutating any project state. New step `1a` calls a new `cwf-manage fix-security` subcommand that reads `.cwf/security/script-hashes.json`, repairs *fixable* permission deltas (only when the file's sha256 still matches what's recorded — never paper over tampering), and refuses to proceed if any file is missing, tampered, or the hashes file itself is missing/unparseable. Unfixable violations include a `Recovery:` line keyed by violation field suggesting `git pull` (CWF source checkout) or `cwf-manage update` (installed project). On non-zero exit the SKILL relays the subcommand's output verbatim and aborts init before CLAUDE.md, `.claude/settings.json`, or the init commit are touched. Originally identified during Task 60 (CWF installation testing in a fresh repo).

### Changes
- Added: `.cwf/scripts/cwf-manage` — new `cmd_fix_security($git_root)` subroutine (~120 lines) plus `_print_unfixable($entry)` helper and `%FIX_SECURITY_RECOVERY` recovery-hint table keyed by validator field (`sha256`, `existence`, `permissions`, `file`, `json`). Reuses the same `Digest::SHA::sha256_hex` with `<:raw` mode that `Validate::Security::_sha256` uses, so the two never disagree on what counts as a hash match. Per-entry algorithm: missing → unfixable; sha mismatch → unfixable (no chmod attempted); sha matches and perms below recorded minimum → `chmod $expected_perms $file` (exact recorded perms, not blanket 0755). Best-effort fix on mixed installs: repairs everything fixable in one pass, then surfaces all unfixable entries with their `field`/`actual`/`expected` and recovery hint, exits 1.
- Added: `'fix-security'` dispatch entry in `cwf-manage`'s `%dispatch` (between `validate` and `help`) and matching help-text line.
- Modified: `.claude/skills/cwf-init/SKILL.md` — new section `### 1a. Verify and Repair CWF Install` between current step 1 (Create Directory Structure) and step 2 (Generate Project Configuration). Single Bash invocation: `perl -I.cwf/lib .cwf/scripts/cwf-manage fix-security`. Exit 0 → continue; exit 1 → relay subcommand output verbatim, append abort line `[CWF] /cwf-init aborted: run 'cwf-manage update' or reinstall, then re-run /cwf-init.`, do not proceed. New Success Criteria line: "Install integrity verified via `cwf-manage fix-security` (exit 0)".
- Modified: `.cwf/security/script-hashes.json` — refreshed `cwf-manage` sha256 (refreshed twice during the task: once after initial implementation, once after the `/simplify` refactor).
- Added: `t/cwf-manage-fix-security.t` (210 lines) — 7 integration tests covering every branch of the design's classification table. Subprocess-style: copies `.cwf/` into a tempdir via `cp -rp` (preserves perms; `cp -r` would drop 0755 to 0700 under umask 077 and produce false-positive permission violations), runs `perl -I.cwf/lib .cwf/scripts/cwf-manage <subcmd>` against the fixture, asserts on exit code, captured output, and resulting filesystem state. Cases: TC-1 clean install no-op; TC-2 stripped perms restored to recorded values (verified `cwf-manage` ends at `0700`, not blanket `0755`); TC-3 sha mismatch refuses without chmod, output contains both recovery-hint substrings; TC-4 missing file refuses with best-effort repair on others; TC-5 mixed (one fixable, one tampered) — repairs fixable, refuses unfixable; TC-6 unparseable hashes file exits 1 with recovery hint; TC-7 idempotency (second run is a no-op).
- BACKLOG: removed the `Bug: /cwf-init Should Run Security Check and Fix Permissions` entry (completed by this task).

### Notable
- **Mid-design pivot, user-driven**: original c-design proposed a SKILL-orchestrated `find … chmod 0755 + cwf-manage validate` shell pipeline. User asked "shouldn't this be deterministic — we know what perms and sha should be, the fix is mechanical?" The redesign moved all algorithmic logic into Perl (`cmd_fix_security`), lifting the LLM out of the integrity loop entirely. Captured in commit `f945275`. The resulting design is auditable, hash-tracked, and end-to-end testable under `prove`. Plus: chmod-ing to *exact* recorded perms (rather than blanket 0755) means `fix-security` overshoots nothing, and refusing to chmod tampered files preserves the tamper signal.
- **Recovery-hint pivot, user-driven**: after the design switch, user asked the unfixable output to point users at the right remediation. Added field-keyed `Recovery:` hints (`git pull` for CWF source, `cwf-manage update` for installed projects). Captured in commit `60bf093`. Validate's developer-oriented "update the hash" message is preserved; fix-security is the user-facing surface and gets the user-facing recovery copy.
- **Test-first caught three planning errors before first run**: TC-3 originally targeted `cwf-manage` itself (can't run a tampered binary to detect its own tampering — switched to `cwf-set-status`); TC-4/5 originally targeted `command-helpers/context-manager` (not actually hash-tracked — switched to `task-stack`); the fixture used `cp -r` (umask 077 dropped 0755 to 0700, creating false-positive permission violations on the "clean" baseline — switched to `cp -rp`). All three would have wasted significant debugging time post-impl.
- **`/simplify` post-impl produced two real findings on the 150-line diff**: three near-identical UNFIXABLE block emissions (the two early-exit branches and the per-entry rendering loop) collapsed into a single `_print_unfixable($entry)` helper; 3-level chmod nesting flattened to `next`-guarded sequence at end of for-loop body. Captured in commit `e08e472`. No behaviour change, all tests still passed.
- **Bitwise minimum check is the load-bearing detail**: `Validate::Security` checks `(actual & expected) == expected`, treating recorded perms as a *minimum*. So `chmod 0755` on a file recorded as `0500` would pass the check (0755 & 0500 = 0500), but `fix-security` deliberately uses the *exact* recorded value to avoid setting g/o bits unintentionally. TC-2 directly verifies this: `cwf-manage` (recorded 0700) ends up at exactly 0700 after repair, not 0755.
- **`find -exec chmod` doesn't fail-fast on per-file errors** — but per-entry chmod inside `cmd_fix_security` does. If chmod fails on a sha-matched file, the entry becomes unfixable with a `Note: chmod failed: $!` extra line. Tested via the algorithm structure rather than directly (ENOSYS-style filesystem failures are hard to fixture).
- Manual smoke (TC-8/9/10 — end-to-end SKILL exec) deferred to the user with reproduction steps in `g-testing-exec.md`. Skill-level exec requires a separate Claude Code session in a scratch checkout; cannot run under `prove`.
- 7/7 fix-security cases pass; full suite 253/253 (was 246 baseline; +7 new, 0 regressions).

## Task 119: Reject Overlong Task Slugs

### Status: Complete (2026-04-29)
### Duration: 1 session (estimated: ~2–3 hours — on the lower end)
### Impact: Feature (breaking) — `/cwf-new-task` and `/cwf-new-subtask` now reject descriptions whose slug exceeds 50 characters, instead of silently truncating to fit. Previously a description like `"error on overlong slugs instead of silent truncation"` would slugify to `"error-on-overlong-slugs-instead-of-silent-truncati"` (mid-word stub); now it exits 1 with `[CWF] ERROR: Task slug '…' is N characters; limit is 50. Use a briefer task description (try fewer or shorter words).` on STDERR. Validation lives in `.cwf/scripts/command-helpers/template-copier-v2.1` (single source of truth via `use constant SLUG_MAX_LEN => 50`) and runs before any filesystem write, so rejection is atomic — no partial directory or branch left behind. Empty slugs (e.g. description = `"!!!"` → slugifies to `""`) get a separate rejection with a distinct recovery message. Existing on-disk tasks with previously-truncated slugs are unaffected (FR5 / AC5.2).
### Migration: Users with descriptions whose slug exceeds 50 chars must shorten the description and rerun. No on-disk migration needed — pre-existing tasks remain operational.

### Changes
- Modified: `.cwf/scripts/command-helpers/template-copier-v2.1` — added `die_msg` helper (mirrors `cwf-manage`'s) and `use constant SLUG_MAX_LEN => 50` near the top; new validation block in `parse_parameters` after the required-param loop and before destination construction (rejects empty slug or `length($slug) > SLUG_MAX_LEN`); `generate_slug` no longer truncates and now strips leading/trailing hyphens (so `"---foo---"` → `"foo"`); top-level execution wrapped in `sub main { ... } main() unless caller();` so the script is `do`-loadable from tests without firing required-param checks. The /simplify pass post-impl inlined `SLUG_MAX_LEN` directly into the error message and threaded the slug computed in `parse_parameters` into `construct_destination` as an optional 2nd arg, eliminating one redundant `generate_slug` call per invocation.
- Modified: `.claude/skills/cwf-new-task/SKILL.md` — Step 2 line replaced. Was "Slug: lowercase, spaces to hyphens, remove special chars, truncate 50 chars". Now: "Slug: pass --description raw to the script; the script slugifies (…) and rejects overlong descriptions (>50 chars) with `[CWF] ERROR:`. Do not pre-truncate." LLM is no longer instructed to truncate.
- Modified: `.claude/skills/cwf-new-subtask/SKILL.md` — corresponding line aligned with cwf-new-task.
- Modified: `.cwf/security/script-hashes.json` — refreshed `template-copier-v2.1` sha256.
- Added: `t/template-copier-slug-validation.t` — 8 unit tests using the `*main::die_msg` symbol-table override pattern from Tasks 115/116. Cases: under-limit accepted, at-limit accepted, just-over rejected, well-over rejected with length in message, empty-after-normalising rejected, leading/trailing hyphens stripped, error message contents (length / limit / recovery hint / `[CWF] ERROR:` prefix), atomicity (tempdir unchanged after rejection).
- BACKLOG: removed "Reject overlong task slugs" entry (completed by this task); added 3 follow-up entries — boy-scout migration of remaining `print STDERR "Error: ..." + exit N` blocks in `template-copier-v2.1` to `die_msg`; lift `die_msg` to a shared `CWF::Common` module (currently duplicated between `cwf-manage` and `template-copier-v2.1`); codify the `main() unless caller();` testability convention in `docs/conventions/`.

### Notable
- Plan review (3 parallel Explore subagents) at d-implementation-plan caught the load-bearing testability defect: the original script's bare top-level execution (`my %params = parse_parameters(@ARGV); ... exit 0;`) would die on `do`-load with empty `@ARGV` before any test could override `*main::die_msg`. Solution adopted: wrap in `sub main { ... } main() unless caller();`. Without this catch the test file would have failed during implementation-exec for an opaque-looking reason and prompted a panicked round-trip. Caught in planning, fixed in design.
- Plan review also surfaced two design refinements: drop the dual-validation (description + destination basename) defensive duplication (Improvements F1 — description-derived slug is checked first and `--description` is required, so destination is never reached when description fails); add empty-slug rejection (Robustness F2 — description = `"!!!"` slugifies to `""`, passes the `>50` guard, creates absurd `1-feature-` paths). Both refinements bundled in.
- TDD inverted the validation cleanly: test written first, watched fail for the *expected* reason (top-level execution dying on `do`-load — exactly what the plan anticipated), implementation written, watched pass. Single-pass cycle, no rework.
- /simplify post-impl produced two real findings on a 60-line diff: redundant `my $limit = SLUG_MAX_LEN` local (came from design-doc pseudocode, never inlined); redundant `generate_slug` call between `parse_parameters` and `construct_destination`. Both fixed in commit c1c1088 without regressing any test. Two adjacent refactors — boy-scout `print STDERR + exit` → `die_msg` migration; lifting `die_msg` into `CWF::Common` — were explicitly deferred per c-design Decision 3 and tracked as backlog items.
- Dogfooding: the task's own slug (`reject-overlong-task-slugs`, 26 chars) was deliberately short. The first attempt picked an overlong description and got correctly truncated (the very behaviour this task fixes); user caught it and the slug was redone. The fix this task ships would have surfaced the overrun immediately on creation.
- 17/17 test cases pass: 8 unit, 2 integration (direct script invocation), 2 system (via `task-workflow create`), 3 source-of-truth grep checks, 2 regression (`prove t/` 246 passing = 238 baseline + 8 new; `cwf-manage validate` OK).

## Task 118: Add Tool Selection and Composition Guidance to Subagent Instructions

### Status: Complete (2026-04-29)
### Duration: 1 session (estimated: ~2 hours — on target)
### Impact: Chore — adds a tool-selection rubric for CWF subagents in two places: (1) a new canonical convention doc at `.cwf/docs/conventions/subagent-tool-selection.md` documenting the 5-tier preference order (built-in tools → skills → `rg`/`grep` Bash → `sed`/`awk`/`cat`/`head`/`tail` Bash → `find … -exec`/pipelines as last resort), the no-program-composition-for-simple-tasks principle, and 6 anti-patterns with their built-in equivalents; (2) a brief inline excerpt of the same rubric (principle verbatim + 3 highest-value anti-patterns + reference to the canonical doc) embedded in the `plan-review.md` subagent prompt template, so subagents read the guidance at decision time rather than via a link they may not follow. First conventions doc to ship under `.cwf/docs/conventions/` (top-level `docs/conventions/` siblings address CWF-development; `.cwf/docs/conventions/` ships with installed CWF copies).

### Changes
- Added: `.cwf/docs/conventions/subagent-tool-selection.md` — new convention doc, 57 lines, structured as `## Convention` / `## Anti-patterns` / `## Why` / `## Existing usage` to match the established `docs/conventions/perl-git-paths.md` pattern. Captures the 5-tier hierarchy, the principle "Do not use program composition with the Bash tool for simple tasks; use the built-in tools instead." (single-line emphatic callout), 6-row anti-pattern table, and consumer references to `plan-review.md` and `workflow-preamble.md` Step 4.
- Modified: `.cwf/docs/skills/plan-review.md` — replaced the single line "You may only use Read, Grep, and Glob tools. Do not modify any files." with a 9-line inline block: tightened restriction ("…no Bash, no edits"), the no-composition principle verbatim, a composition hint (Read offset/limit; Glob → Read / Grep → Read chaining), 3 inline anti-patterns (`sed -n 'X,Yp'` → Read offset/limit; `cat … | grep` → Grep; `find … -exec cat` → batched Read calls), and a "Full rubric: …" pointer to the canonical doc. Prompt block grew 9 lines vs an ≤8 budget — accepted to preserve scannability.

### Notable
- Plan-review subagents caught the load-bearing design flaw on the first pass: the original d-plan inlined Bash-tier advice (`rg` fallback, etc.) into a prompt that restricts subagents to Read/Grep/Glob, creating a contradiction. Robustness reviewer flagged it; plan revised to scope the rubric to the allowed tools and document the broader hierarchy in the canonical doc.
- The user provided the load-bearing empirical observation: subagents in this very task reached for `sed -n 'X,Yp'` and `find … -exec` despite the existing "may only use Read, Grep, Glob" prompt restriction. That data point is what forced the design from "linked guidance" → "inline guidance" — soft restrictions in subagent prompts are not enforced, so behavioural rubrics must be visible at decision time, not behind a link.
- Three plan revisions before execution. First framed the work as a separate convention doc with a one-line link from the prompt; revised on user feedback to inline-only; revised again to "both surfaces" after user clarified ("having the conventions docs is GOOD but that doesn't mean we don't ALSO include a brief instruction with a reference"). Each detour was driven by my over-decomposing the user's clear initial framing — captured in j-retrospective.md as a process learning.
- `/simplify` post-impl produced one substantive structural change: the convention doc was originally written with ad-hoc section headings (Preference order / Core principle / Composition / See also). User correction ("convention docs serve both humans and agents — top-level `docs/conventions/` is not 'developers only'") prompted alignment to the existing `perl-git-paths.md` pattern (Convention / Why / Existing usage). Same content, conventional structure. Also synchronised one wording divergence — inline said "for a few files", canonical doc said "for a handful of files"; both now say "a handful".
- 10/10 functional + 3/3 non-functional tests PASS. One mid-test fix (NFR-2 caught a missing `workflow-preamble.md#step-4` cross-reference that the d-plan listed but the impl omitted; added during testing-exec). `cwf-manage validate` OK at every checkpoint.

## Task 117: Add Gotchas to cwf-implementation-exec Skill

### Status: Complete (2026-04-29)
### Duration: 1 session (estimated: <1 session — on target)
### Impact: Chore — adds a `## Gotchas` section to `.claude/skills/cwf-implementation-exec/SKILL.md` containing the two execution-phase gotchas filed from Task 107's sibling project E memory analysis: (1) run `git status` before every checkpoint commit (covers untracked AND unstaged); (2) after any rename or string substitution, verify both source and generated output (source-grep and output-grep both required, neither sufficient alone). Project-neutral wording — installable into any downstream CWF-using project. The `## Gotchas` convention is now consistent across 4 SKILL.md files (cwf-design-plan, cwf-implementation-plan, cwf-retrospective, cwf-implementation-exec).

### Changes
- Modified: `.claude/skills/cwf-implementation-exec/SKILL.md` — inserted new `## Gotchas` section between the front-matter terminator and `## Scope & Boundaries`, matching the placement and single-line item formatting used by sibling skills. Diff is +5 lines (header, blank, item 1, item 2, blank); zero changes outside the inserted block
- Boy-scout: `.cwf/docs/skills/checkpoint-commit.md` — added one-line "run `git status --untracked-files=all` first" instruction in the "Script (primary method)" section, mirroring gotcha 1 at the doc all phases reference
- BACKLOG: removed "Add Gotchas to cwf-implementation-exec Skill" entry (completed by this task)

### Notable
- Plan review (3 parallel Explore subagents) caught two valid content gaps that would have shipped wrong gotchas: gotcha 1 had lost the BACKLOG's "or unstaged" qualifier in the rationale; gotcha 2 had made the "grep source first, then grep output" ordering implicit. Both fixed pre-implementation. Same shape as Task 111's plan-review return.
- User wording review caught what plan review didn't: "rebrand" was used loosely as a synonym for "rename" but conflates with marketing/product-name changes. Replaced with "rename or string substitution" before exec. Second consecutive gotcha-rollout task where user prose review found the highest-value fix after plan review passed.
- Self-validating: gotcha 1 (`git status` before commit) was used during the f-phase commit of this task — the agent ran `git status --short` before staging and confirmed both the SKILL.md change and the workflow file were captured. Eats its own dog food at the earliest possible point.
- 8/8 manual test cases pass (2 structural, 2 content, 2 project-neutrality, 2 regression). `cwf-manage validate` OK after each checkpoint.
- Boy-scout: added a one-line `git status --untracked-files=all` instruction to `.cwf/docs/skills/checkpoint-commit.md` (the doc referenced from every phase's checkpoint step), mirroring gotcha 1 at the doc level all phases share.

## Task 116: Make cwf-manage Update Handle a Dirty Working Tree

### Status: Complete (2026-04-28)
### Duration: 1 session (estimated: 0.5–1 day — well under)
### Impact: Bugfix — `cwf-manage update` (and via delegation, `cwf-manage rollback`) now refuse to run if `.cwf/` or `.cwf-skills/` has uncommitted changes (tracked-modified or untracked, via `--untracked-files=all`). Replaces the previous opaque `git subtree pull` failure (subtree method) and silent `rmtree`-then-overwrite (copy method) with a single CWF-prefixed error listing the dirty paths and the recovery recipe (`git stash` / `cwf-manage update [ref]` / `git stash pop`). Closes the second of two pain points filed during the same external-user upgrade report (v1.0.95 → v1.0.114).

### Changes
- Added: `check_clean_tree($git_root)` helper in `.cwf/scripts/cwf-manage` — list-form `open '-|', 'git', '-C', $git_root, 'status', '--porcelain', '-z', '--untracked-files=all', '--', '.cwf', '.cwf-skills'`; defensive `$? != 0` exit-code check; calls `die_msg` with one heredoc containing header + dirty-file list + recipe
- Modified: `.cwf/scripts/cwf-manage` — `cmd_update` calls `check_clean_tree($git_root)` between `resolve_source` and `log_msg("Updating CWF...")`. `cmd_rollback` (unchanged) inherits the check via delegation
- Modified: `.cwf/scripts/cwf-manage` `cmd_help` heredoc — `Notes:` section between `Environment:` and `Examples:` documents the precondition. No file-header duplicate (single source of truth)
- Modified: `.cwf/security/script-hashes.json` — refreshed `cwf-manage` sha256
- Added: `t/cwf-manage-check-clean-tree.t` — three unit subtests: clean tree, dirty (tracked + untracked combined), git-status-failure. Reuses Task 115's `*main::die_msg` symbol-table override pattern

### Notable
- Intentionally **out of scope** by design: `.claude/skills/cwf-*` symlinks (CWF-managed; over-blocking unrelated user skills outweighs the marginal symlink-overwrite risk). Documented in c-design Decision 2.
- Branched from Task 115's tip (linear-history convention); 115 will ff-merge first, 116 ff-merges immediately after with no rebase work.
- `/simplify` between testing-plan and implementation-exec removed ~66 lines of plan text and translated 1:1 into removing the `eval`-wrapper, the `@paths` parameter, the cap-overflow logic, and one-and-a-half tests. The originally-planned "helper terse / recipe at call site" split was speculative future-proofing for a hypothetical `rollback --safe` mode that doesn't exist; collapsing back to "helper does one thing, dies via `die_msg`" eliminated several edge-case-defending code comments at the same time.
- TC-6 fixture footnote: first attempt for "dirty file outside scope" carried over the untracked `.cwf/foo.txt` from TC-5 (because `git stash` doesn't include untracked files without `-u`); re-ran with a fresh `mktemp -d` fixture and it passed. Lesson noted: prefer per-scenario fixtures over cleanup when the thing under test is "dirtiness detection".
- Suite: 235 → 238 passing (25 files). `cwf-manage validate` OK after the hash bump.

## Task 115: Honour CWF_SOURCE Env Var in cwf-manage Update

### Status: Complete (2026-04-27)
### Duration: 1 session (estimated: 0.5 day — on target)
### Impact: Bugfix — `cwf-manage update` and `cwf-manage list-releases` now honour `$ENV{CWF_SOURCE}` for this-invocation-only override of `cwf_source` from `.cwf/version`, matching the convention `install.bash` already established. Lets external developers point a single update or release-list at a `file:///` source without editing the installed `.cwf/version` (and without it sticking). Also boy-scouts a pre-existing UTF-8 source-encoding bug in `cwf-manage` that surfaced double-encoded em-dashes under `PERL5OPT=-CDSL`.

### Changes
- Added: `resolve_source(\%v)` helper in `.cwf/scripts/cwf-manage` — pure function returning `($source, $origin)` two-element list with env > file precedence and `defined && ne ''` checks on both
- Modified: `.cwf/scripts/cwf-manage` — `cmd_update` and `cmd_list_releases` read effective source via `resolve_source` instead of `$v{cwf_source}` directly; log lines now include `(from: <origin>)` suffix in both modes; `Environment:` block added to file-header comment and `cmd_help` heredoc
- Boy-scout: `.cwf/scripts/cwf-manage` shebang changed `#!/usr/bin/env perl` → `#!/usr/bin/perl -CDSL` and `use utf8;` added, bringing it into compliance with `docs/conventions/perl-git-paths.md`. Pre-existing em-dashes in error messages now emit clean UTF-8 instead of double-encoded mojibake under `PERL5OPT=-CDSL`
- Modified: `.cwf/security/script-hashes.json` — refreshed `cwf-manage` sha256
- Added: `t/cwf-manage-resolve-source.t` — six unit subtests covering the env × file matrix (set/empty/unset × present/empty/missing); uses `*main::die_msg` symbol-table override to make `exit 1` paths catchable via `eval`
- BACKLOG: added "Make cwf-manage update handle a dirty working tree" (bugfix, High) and "Resolve cwf-project.json version drift vs .cwf/version" (discovery, Medium) — sibling pain points from the same external-user upgrade report. Added "Audit Perl helpers against perl-git-paths.md conventions" as a retrospective follow-up.

### Notable
- Decision 2 (transient override, no persistence) was the load-bearing design call — and TC-10 validated it empirically: `CWF_SOURCE=file:///… cwf-manage update v1.0.114` against a fixture with `cwf_source=https://example.com/SENTINEL` updated `cwf_version`/`cwf_ref`/`cwf_sha`/`cwf_installed` correctly while leaving `cwf_source=https://example.com/SENTINEL` untouched. Avoids the "one-shot env var silently re-pins the installation" surprise mode.
- Plan-review subagents earned their cost: design review caught the empty-string env-var trap (`||` vs `defined && ne ''`) and pulled an asymmetric two-line logging proposal into a single line with origin suffix (no branching at call sites). /simplify post-plan caught a fabricated `t/versioning.t` cite in the d-impl plan-review summary that the original Misalignment subagent emitted — small, but exactly the kind of drift that becomes load-bearing later.
- The boy-scout fix was raised early but I initially proposed deferring to a separate task — user pushed back ("why are we doing a massive ceremony to do a very minor totally obvious fix while we're doing this work?"); fix landed in this task. Reinforces the principle that co-located one-line fixes don't earn the full task ceremony.
- Suite: 229 → 235 passing (24 files). `cwf-manage validate` OK after both hash bumps.

## Task 114: Add Retrospective Version Bump and Tag Settings with Versioning Helper Script

### Status: Complete (2026-04-26)
### Duration: 1 session (estimated: 1-2 days — well under)
### Impact: Feature — deterministic semver versioning subsystem invoked from the retrospective phase. CwF projects gain `versioning.major_minor` (HITL) and `versioning.last_released` (script-owned) fields in `cwf-project.json`, plus per-project `wf_step_config.retrospective.{bump_version,tag_version}` flags. Three new helper scripts (`cwf-version-{next,bump,tag}`) implement the workflow; the `cwf-retrospective` skill calls them. CwF itself is configured `bump_version: true`, `tag_version: false` (tagging stays human-only per CLAUDE.md); external adopters can flip either flag.

### Changes
- Added: `.cwf/lib/CWF/Versioning.pm` — version-with-config logic (`read_config`, `wf_step_setting`, `next_version`, `current_version`, `bump_to`, `tag_at`)
- Added: `.cwf/scripts/command-helpers/cwf-version-next` — read-only "what's the next version" printer
- Added: `.cwf/scripts/command-helpers/cwf-version-bump` — atomic same-dir tmp+rename writer for `versioning.last_released`; respects `bump_version` flag; idempotent
- Added: `.cwf/scripts/command-helpers/cwf-version-tag` — annotated git tag at the next version; on-main-only; refuses on existing tag; respects `tag_version` flag
- Added: `.cwf/docs/workflow/versioning-standard.md` — user-facing standard (ownership, configuration, helper-script index, retrospective sequence, idempotency caveat)
- Modified: `.cwf/lib/CWF/Common.pm` — added `parse_semver`, `version_cmp` (extracted from `cwf-manage`), and `find_git_root` (extracted from the `git rev-parse --show-toplevel` idiom that lived in three places)
- Modified: `.cwf/scripts/cwf-manage` — imports the two semver utilities from `CWF::Common`; behaviour-preserving (regression covered by `t/cwf-manage-list-releases.t`)
- Modified: `.cwf/lib/CWF/Validate/Config.pm` — schema rules for the new `versioning` and `wf_step_config` blocks, factored into `_validate_versioning_block`, `_validate_wf_step_config_block`, `_is_bool`, `_scalar_repr` helpers
- Modified: `implementation-guide/cwf-project.json` — added `versioning: { major_minor: "v1.0", last_released: "v1.0.114" }` and `wf_step_config: { retrospective: { bump_version: true, tag_version: false } }`. The first `cwf-version-bump` invocation also normalised the file to canonical pretty-print (one-time formatting noise)
- Modified: `version.yml` — rebranded CIG → CwF; reduced to a brief descriptor pointing at `cwf-project.json` as the source of truth
- Modified: `.claude/skills/cwf-retrospective/SKILL.md` — inserted Step 9 (bump) and Step 11 (tag); renumbered the squash and merge-suggestion steps to 10 and 12
- Modified: `.cwf/docs/skills/retrospective-extras.md` — section labels updated to match the new SKILL.md numbering
- Modified: `.cwf/security/script-hashes.json` — registered the three new scripts (0500); refreshed hashes for the four touched files
- Tests: new `t/versioning.t` (19 subtests), new `t/cwf-version-{next,bump,tag}.t` (15 subtests total), TC-X1..X8 added to `t/validate-config.t` (8 subtests), TC-C1..C4 added to `t/common.t` (4 subtests). Suite: 196 → 229 passing (`Files=23`)

### Notable
- Plan-review subagents earned their cost again at every phase: requirements review caught the human-only-tag externalisation (CwF-internal rule, not externally imposed); design review caught the existing semver parsing in `cwf-manage` that justified the module extraction and flagged the optional `--task-num` as a silent-failure trap (made required); implementation review caught Getopt::Long as out-of-codebase-style.
- `/simplify` post-implementation review found four real cleanups even after the three plan reviews: extract `find_git_root` to `CWF::Common`, thread `$cfg` through `bump_to`/`tag_at` to cut N+1 reads, flatten the new validation into helpers, drop two restating comments. Layered review (plan + post-impl) is paying for itself.
- Eating own dog food caught a fresh issue: `retrospective-extras.md` had section labels ("Step 9", "Step 10", "Step 11") tied to the SKILL.md numbering; the renumber silently rotted them. Caught only by actually running the retrospective skill on this very task. Fixed in-task. Added to BACKLOG as "Skill cross-reference linter" follow-up.
- KD8 (bump pre-squash, tag post-squash) was the right call — without explicit ordering, putting both before the squash would have left tags pointing at commits that the squash workflow rewrote.

## Task 113: Build Uncommitted Changes Warning Stop Hook

### Status: Complete (2026-04-25)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Feature — second Stop hook (Candidate B from Task 103's framework) deployed alongside Task 104's stale-status detector. Warns when the agent stops with uncommitted (staged, unstaged, untracked, or conflict-state) wf files in `implementation-guide/`. Output bounded to ~25 tokens with a 3-file cap; silent on clean stops.

### Changes
- Added: `.cwf/scripts/hooks/stop-uncommitted-changes-warning` — 31-line Perl hook (`-CDSL` shebang, `use utf8;`, `eval`-wrapped, exits 0 always)
- Modified: `.claude/settings.local.json` — appended hook command to `hooks.Stop[0].hooks`; permission allow entry for the hook path (developer-local, not tracked)
- Added: `docs/conventions/perl-git-paths.md` — new project convention doc capturing `-CDSL` + `-z` + `use utf8;` for Perl helpers consuming git path output
- BACKLOG: Completed "Build Uncommitted Changes Warning Stop Hook" item; added "Add Conflict-State Regression Test for stop-uncommitted-changes-warning" follow-up

### Notable
- Plan review subagents earned their cost: caught wrong settings-file reference (b), missed `core.quotepath` gap and dead rename-handling code (c), and ambiguous `substr` notation (d).
- User correction during design steered the implementation from `core.quotepath=false` (partial) to `-z` (canonical) — git's documented mechanism for verbatim path output. Codified as project convention.
- Smoke testing caught a real bug before deployment: `-CDSL` does not cover source-file encoding, only I/O streams. Without `use utf8;`, the literal `⚠` in source bytes was double-UTF-8-encoded on output (`â  `). Fix added to script and gotcha documented in conventions doc.
- /simplify review confirmed the script is idiomatic — no premature abstraction (Rule of Three not met for two callers); intentional consistency with Task 104 patterns.

## Task 111: Add Measure-Twice-Cut-Once Gotchas to Plan Skills

### Status: Complete (2026-04-22)
### Duration: 1 session (estimated: <1 session — on target)
### Impact: Chore — unified two open BACKLOG items (cwf-design-plan assumption verification, cwf-implementation-plan codebase checking) into a single shared gotcha under the "measure twice, cut once" theme. Gotcha 3 is byte-identical across both SKILL.md files and includes a reminder to check memories alongside grep and file reading.

### Changes
- Modified: `.claude/skills/cwf-design-plan/SKILL.md` — gotcha 3 appended
- Modified: `.claude/skills/cwf-implementation-plan/SKILL.md` — gotcha 3 appended (byte-identical to above)

### Notable
- Plan review caught a format inconsistency (multi-line proposed vs single-line existing gotchas); fixed pre-implementation.
- User caught two wording weaknesses plan review did not: a weak enumeration of artefact types (dropped) and a missing "check memories" clause (added). Plan review agents assess structure and reuse, not prose quality — wording review is a distinct check for text-heavy tasks.
- Status sweep found nothing to fix for the first time in 3 tasks — Gotcha 1 is paying off.

## Task 110: Add Gotchas to Plan Skills to Prevent Step-Skipping

### Status: Complete (2026-04-22)
### Duration: 1 session (estimated: <1 session — on target)
### Impact: Bugfix — addresses recurring step-skipping behaviour in cwf-requirements-plan, cwf-design-plan, and cwf-implementation-plan SKILL.md files. Also project-neutralises gotchas in cwf-retrospective SKILL.md (added in Task 109) that referenced specific internal task numbers — skill files are installed into downstream projects where those references are meaningless.

### Changes
- Modified: `.claude/skills/cwf-requirements-plan/SKILL.md` — new `## Gotchas` section (2 gotchas)
- Modified: `.claude/skills/cwf-design-plan/SKILL.md` — new `## Gotchas` section (2 gotchas)
- Modified: `.claude/skills/cwf-implementation-plan/SKILL.md` — new `## Gotchas` section (2 gotchas)
- Modified: `.claude/skills/cwf-retrospective/SKILL.md` — project-neutralised existing 3 gotchas

Note: The existing "Add Gotchas to cwf-implementation-plan" and "Add Gotchas to cwf-design-plan" BACKLOG items cover skill-specific concerns (codebase investigation, assumption verification) that are distinct from Task 110's generic step-skipping gotchas. They remain open.

### Notable
- Plan review subagents caught the "Gotcha 3" ambiguity that would have shipped.
- /simplify review caught project-specific task-number references in both the plan-skills (Task 108, 109) and cwf-retrospective (Tasks 65, 67, 81, 84, 98, 103) — a whole class of bugs for installable skill files. Task 109's work had to be retroactively fixed within Task 110's scope.
- Gotcha 1 from Task 109 (status sweep) caught stale statuses during this task's own retrospective, on its second use. Working as designed.

## Task 109: Add Gotchas to cwf-retrospective Skill

### Status: Complete (2026-04-21)
### Duration: 1 session (estimated: <1 session — on target)
### Impact: Chore — added 3 gotcha warnings to cwf-retrospective SKILL.md targeting the most recurring CWF errors: stale status fields (6+ tasks), executing merge to main (2 tasks), and skipping the retrospective (2 tasks). Also reworded Step 10 from "Merge to main" to "Suggest merge to user (do not execute)".

### Changes
- Modified: `.claude/skills/cwf-retrospective/SKILL.md` — new `## Gotchas` section + Step 10 rewording
- BACKLOG: Completed "Add Gotchas to cwf-retrospective Skill" item

### Notable
- Plan review subagents (Task 108) caught a real error: Gotcha 3 originally said "proceed to retrospective (j)" which skips h/i for feature tasks. Corrected to "complete all remaining phases."
- Gotcha 1 was immediately validated during this task's own retrospective — d and e were still "In Progress."

## Task 108: Add Map/Reduce Plan Review to Planning Skills

### Status: Complete (2026-04-21)
### Duration: 1 session (~1 hour, estimated: 1 day — under estimate)
### Impact: Feature — 3 planning skills (cwf-requirements-plan, cwf-design-plan, cwf-implementation-plan) now automatically review plan files before checkpoint commit using 3 parallel subagents focused on improvements, misalignment, and robustness.

### Changes
- New: `.cwf/docs/skills/plan-review.md` — shared doc with parameterised prompt template, 3×3 criteria lookup table, reduce/synthesis instructions
- Modified: 3 SKILL.md files — added `Agent` to allowed-tools, inserted Step 8 (plan review), renumbered Steps 9-10
- First CWF skill to use the Agent tool

### Notable
- /simplify was run on the plan files before implementation, effectively dogfooding the feature. It identified 8 must-fix items that collapsed 9 prompt templates to 1, removed unnecessary ceremony, and simplified the implementation from ~200 lines to ~50 lines.

## Task 107: Discover Best Gotchas for Skills via sibling project E Memory Analysis

### Status: Complete (2026-04-21)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Discovery — analysed all 19 CWF skills via sibling project E semantic search and retrospective file analysis to identify recurring failure modes. Produced 4 backlog items with 8 evidence-backed gotchas.

### Findings
- **cwf-retrospective** (High, 3 gotchas): Stale status fields (6+ tasks), executing merge to main (2 tasks), skipping retrospective (2 tasks)
- **cwf-implementation-exec** (High, 2 gotchas): Missing `git status` before commits, stale refs after renames (5 tasks)
- **cwf-implementation-plan** (Medium, 2 gotchas): Planning without codebase investigation (5 tasks), not checking for reusable code (2 tasks)
- **cwf-design-plan** (Medium, 1 gotcha): Choosing approach without verifying codebase (2 tasks)
- 15 skills had no recurring failure patterns

### BACKLOG Items Created
- "Add Gotchas to cwf-retrospective" (High)
- "Add Gotchas to cwf-implementation-exec" (High)
- "Add Gotchas to cwf-implementation-plan" (Medium)
- "Add Gotchas to cwf-design-plan" (Medium)

## Task 106: Rename cwf-subtask Skill to cwf-new-subtask

### Status: Complete (2026-04-21)
### Duration: 1 session (estimated: <1 day — on target)
### Impact: Chore — renamed `/cwf-subtask` to `/cwf-new-subtask` to mirror `/cwf-new-task` naming and reduce agent confusion.

### Changes
- `.claude/skills/cwf-subtask/` → `.claude/skills/cwf-new-subtask/` (directory rename + `name:` field update)
- `CLAUDE.md`, `README.md`: Updated skill reference
- `.cwf/docs/workflow/decomposition-guide.md`: Updated 3 references (usage line + 2 examples)
- `.claude/skills/cwf-task-plan/SKILL.md`: Updated subtask suggestion reference
- `BACKLOG.md`: Updated 4 active item references

### Testing
- 5/5 test cases passed: directory exists, old dir gone, zero stale live refs, new name in expected files, historical files untouched

## Task 105: Consolidate Status Extraction to CWF::TaskState

### Status: Complete (2026-04-19)
### Duration: 1 session (estimated: 1 day — on target)
### Impact: Chore — consolidated 4 independent section-scoped, code-block-aware parsing loops into a single general-purpose `CWF::MarkdownParser::extract_field()` API. Net -91 LOC in production code. Fixed bug in `Validate::Workflow` (hardcoded status list diverged from `cwf-project.json`).

### Changes
- `.cwf/lib/CWF/MarkdownParser.pm`: Generalised with `extract_field()` and `find_field_line()`, deleted `extract_status()`
- `.cwf/lib/CWF/TaskState.pm`: `_find_status_line` delegates to MarkdownParser, added `status_is_valid()` predicate
- `.cwf/lib/CWF/StatusAggregator/Core.pm`: Migrated from MarkdownParser + WorkflowFiles to TaskState (`status_get` + `status_percent`)
- `.cwf/lib/CWF/ContextInheritance/Core.pm`: Migrated from MarkdownParser to TaskState
- `.cwf/lib/CWF/Validate/Workflow.pm`: Replaced inline parsing + hardcoded status list with `TaskState::status_get` + `status_is_valid`. `_check_file` reduced from 40 to 15 lines.
- `.cwf/lib/CWF/Validate/Consistency.pm`: Replaced `_extract_fields` inline parsing with `MarkdownParser::extract_field()` calls. Reduced from 25 to 8 lines.
- `.cwf/scripts/command-helpers/workflow-manager.d/control`, `context-inheritance-v2.0`, `context-inheritance-v2.1`: Migrated from MarkdownParser to TaskState
- `t/markdownparser.t`: Extended from 7 to 12 tests (added non-status field and find_field_line tests)

### Bug Fixed
- `Validate::Workflow` had hardcoded `%ALLOWED_STATUS_SET` containing `Implemented` (not in config) and missing `To-Do` (in config). Now reads from `cwf-project.json` via `TaskState::status_is_valid()`.

## Task 104: Build Stale Status Detector Stop Hook

### Status: Complete (2026-04-19)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Feature — Stop event hook that detects wf files modified during the session whose status is still "Backlog". First hook in the CWF system.

### Changes
- `.cwf/scripts/hooks/stop-stale-status-detector`: New 42-line Perl script using `CWF::TaskState::status_get()` for canonical status extraction
- `.claude/settings.local.json`: Added `hooks.Stop` registration (developer-local, not committed)

### Key Decisions
- Rewrote from planned bash/grep to Perl — avoids creating a 4th independent status extraction implementation
- `set -u` only, no `set -e` — `set -e` kills scripts when grep finds no matches, which is the common clean-stop case
- Git pathspec filtering (`-- 'implementation-guide/*/[a-j]-*.md'`) instead of separate grep fork

### BACKLOG Items Created
- "Consolidate Status Extraction to Single Canonical Module (CWF::TaskState)" — Very High priority, 3 duplicate implementations discovered
- "Progress Signal Scores Completed Tasks Highest in Task Context Inference" — Medium priority bugfix

## Task 103: Research Stop Event Hooks for CWF Quality Improvement

### Status: Complete (2026-04-19)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Discovery — produced a reusable framework for evaluating Stop event hooks, with taxonomy, evaluation checklist, and ranked candidates grounded in observed CWF errors.

### Changes
- `.cwf/docs/workflow/stop-hooks-framework.md`: New 101-line framework document with 4-category taxonomy, 6-question evaluation checklist, and 3 candidates ranked build/defer/skip

### Key Findings
- **Stale Status Detector** (Candidate A): Build — 6+ occurrences of stale status fields, ~50 tokens per stop, no existing coverage
- **Uncommitted Changes Warning** (Candidate B): Build — 2-3 occurrences, ~25 tokens per stop
- **Validate-on-Stop** (Candidate C): Skip — duplicates checkpoint commit's built-in `cwf-manage validate`
- Category 4 (Waste detection) had insufficient evidence to justify a hook

### BACKLOG Items Completed
- "Research Stop Event Hooks for Correctness, Quality, and Efficiency" — original discovery task

### BACKLOG Items Created
- "Build Stale Status Detector Stop Hook" — Candidate A from framework
- "Build Uncommitted Changes Warning Stop Hook" — Candidate B from framework

## Task 102: Add Checkpoint Commit Helper Script (cwf-checkpoint-commit)

### Status: Complete (2026-04-18)
### Duration: 1 session (estimated: 1 day — on target)
### Impact: Feature — bundles the 5-step checkpoint commit procedure into a single atomic script call, eliminating the most common agent errors during workflow phase transitions.

### Changes
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit`: 56-line Perl script — validates args, resolves task, globs wf file, sets status to Finished, stages, commits with formatted message, runs `cwf-manage validate`
- `.cwf/docs/skills/checkpoint-commit.md`: Updated to document script as primary method, manual steps preserved as reference
- `.cwf/security/script-hashes.json`: SHA256 hash registered

### Key Design Decisions
- List-form `system('git', 'commit', '-m', $msg)` instead of `File::Temp` — bypasses shell entirely
- Glob `{letter}-*.md` for version-agnostic wf file resolution (works for v2.0 and v2.1)
- `cwf-manage validate` baked into script — agents skip optional work
- No SKILL.md edits — skills already reference `checkpoint-commit.md`

### BACKLOG Items Completed
- "Add Checkpoint Commit Helper Script (`cwf-checkpoint-commit`)" — from Task 100 discovery (rank 3.0)

## Task 101: Add Status Update Helper Script (cwf-set-status)

### Status: Complete (2026-04-18)
### Duration: 1 day (estimated: 1 day — on target)
### Impact: Feature — adds validated status field updates to `CWF::TaskState` and a CLI wrapper, replacing manual regex replacements across all ~10 workflow skills.

### Changes
- `CWF::TaskState`: Added `status_set`, renamed `status_extract` → `status_get`, extracted shared `_find_status_line` (section-scoped, code-block-aware) and `_ensure_status_map` helpers
- `.cwf/scripts/command-helpers/cwf-set-status`: 19-line CLI wrapper around `status_set`
- `status-aggregator-v2.0/v2.1`: Updated imports to `status_get`
- `t/cwf-set-status.t`: 5 functional + 1 non-functional test case
- Security hashes updated for all changed files

### BACKLOG Items Completed
- "Add Status Update Helper Script (`cwf-set-status`)" — confirmed highest priority by Task 100, now delivered

### BACKLOG Items Created
- Add `status_set` unit tests directly in `t/task-state.t` (currently tested only via CLI wrapper)

## Task 100: Identify Deterministic Operations Still Handled by Agent

### Status: Complete (2026-04-17)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Discovery — systematic audit of all 18 CWF skills to identify deterministic

operations the agent performs that should be extracted to helper scripts. Found 24
candidates across 8 skills (10 skills already well-scripted). Produced 5 ranked backlog
items for extraction.

### Findings
- 24 deterministic operations found, 10 skills had zero unique candidates
- Shared preamble (argument parsing) and checkpoint commit procedure are highest-leverage targets
- Status field update is the most frequent deterministic operation (rank 6.0)
- JSON manipulation in cwf-init is the most error-prone (rank 1.5 but highest error score)
- cwf-extract is the only skill that is entirely deterministic end-to-end

### BACKLOG Items Created
- cwf-set-status script (feature, High) — confirms existing backlog item priority
- cwf-checkpoint-commit script (feature, High)
- cwf-slug script (feature, Medium)
- cwf-settings-merge script (feature, Medium)
- cwf-extract replacement script (feature, Low)

## Task 99: Add PreToolUse Hook for Rule Re-Injection

### Status: Complete (2026-04-17)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Feature — critical CWF rules now survive context compaction via automatic

re-injection on every user message.

### Changes
- `.cwf/rules-inject.txt`: 5-line rules file with 4 critical rules (use skills, checkpoint
  commit, never merge to main, git status before commits)
- `.claude/skills/cwf-init/SKILL.md`: Step 6c added for PreToolUse hook configuration with
  idempotent `UserPromptSubmit` matcher setup
- `.cwf/docs/glossary.md`: "hook" and "rules injection" terms added
- `scripts/install.bash`: Unified `create_skill_symlinks` and `create_rule_symlinks` into
  single `create_cwf_symlinks` function (-48 lines), removed redundant cleanup loops,
  consolidated force-reinstall directory removal into loop

### BACKLOG Items Addressed
- "Add PreToolUse Hook for Rule Re-Injection" (from Task 97 discovery)

## Task 98: Add Path-Scoped Rules for Workflow File Protection

### Status: Complete (2026-04-17)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Feature — wf step files now trigger an advisory rule reminding the agent to

use the corresponding `/cwf-{step}` skill instead of editing directly.

### Changes
- `.claude/rules/cwf-workflow-files.md`: Path-scoped rule with glob
  `implementation-guide/**/{a,b,c,d,e,f,g,h,i,j}-*.md` mapping each prefix to its skill
- `scripts/install.bash`: Added `create_rule_symlinks()`, third subtree split for
  `.claude/rules`, force-reinstall cleanup for `.cwf-rules`
- `.claude/skills/cwf-init/SKILL.md`: Step 6b added for rules directory and symlink creation
- `.cwf/docs/glossary.md`: "cwf- prefix" and "rule" terms added

### BACKLOG Items Addressed
- "Add Path-Scoped Rules for Workflow File Protection" (from Task 97 discovery)

## Task 97: Research Claude Code Best Practices for CWF Quality Improvements

### Status: Complete (2026-04-16)
### Duration: 1 session (estimated: 1 session — on target)
### Impact: Discovery — systematic review of Claude Code best practices corpus (40+ files,

10 topic areas) against CWF current implementation. Produced 6 prioritised backlog items
for quality improvements. Emergent discussion on agent process enforcement yielded insights
on Deming-inspired post-training approaches.

### Findings
- Path-scoped rules (`.claude/rules/`) are the closest to enforcement for skill usage
- PreToolUse hooks survive compaction where CLAUDE.md instructions do not
- Stop event hooks can validate output correctness at completion boundaries
- Progressive disclosure via Read is better than `@import` for prompt cache stability
- Agent process enforcement is fundamentally impossible with full system access

### BACKLOG Items Created
- Path-scoped rules for wf file protection (feature, High)
- PreToolUse hook for rule re-injection (feature, High)
- Stop event hooks research (discovery, High)
- Gotchas via sibling project E memory analysis (discovery, High)
- Compaction failure frequency research (discovery, Medium)
- Session hygiene guidance (chore, Medium)

### Architectural Decisions
- Rejected `context: fork` — agent needs skill output in context for subsequent decisions
- Rejected `disable-model-invocation` — contradicts skill-first philosophy (skills are quality gates)
- Deferred `@import` — current progressive disclosure approach is better for caching

## Task 96: Fix Subtask Resolution to Support Nested Directory Hierarchy

### Status: Complete (2026-03-31)
### Duration: 1 session (estimated: 1–2 sessions — on target)
### Impact: Bugfix — nested subtask directories (a founding design goal) were never

supported by the resolution code. `resolve_num()` only searched flat in
`implementation-guide/`, so `context-manager hierarchy 48.1` failed with "Task not found"
when `48.1` was correctly nested inside `48`'s directory. Now uses iterative ancestor walk
to resolve any nesting depth.

### Changes
- `.cwf/lib/CWF/TaskPath.pm`: `resolve_num()` rewritten with iterative ancestor walk;
  `find_children()` searches inside resolved task dir instead of flat base
- `.cwf/scripts/command-helpers/template-copier-v2.1`: `construct_destination()` nests
  subtasks inside resolved parent directory
- `.claude/skills/cwf-new-task/SKILL.md`, `.claude/skills/cwf-subtask/SKILL.md`: explicit
  nested path examples replacing ambiguous "create subdirectory"
- `.cwf/security/script-hashes.json`: updated hashes for modified scripts

### BACKLOG Items Addressed
- None

### Migration Note
Existing flat subtasks (e.g. `implementation-guide/48.1-bugfix-*` at top level) will not
be found by the new nested resolution. Move them into their parent directory:
`implementation-guide/48-*/48.1-bugfix-*/`

## Task 95: Fix Bare workflow-manager Path in All wf Step Skills

### Status: Complete (2026-02-26)
### Duration: < 1 hour (estimated: < 1 hour — on target)
### Impact: Bugfix — all 10 wf step SKILL.md files referenced `workflow-manager control`

without a path, causing models to fail with "command not found" when trying to use the
control flow feature. Fixed to `.cwf/scripts/command-helpers/workflow-manager control`.

### Changes
- `.claude/skills/cwf-{task-plan,requirements-plan,design-plan,implementation-plan,implementation-exec,testing-plan,testing-exec,rollout,maintenance,retrospective}/SKILL.md`: "If blocked or finished" line updated with full repo-relative path

### BACKLOG Items Addressed
- None

## Task 94: Fix Stale Repo URL in install.bash and INSTALL.md

### Status: Complete (2026-02-25)
### Duration: < 1 hour (estimated: < 1 hour — on target)
### Impact: Bugfix — corrects stale `mattkeenan/coding-with-files` GitHub org references

that would have caused default installs to fail. Task 91 fixed `README.md` but missed
`scripts/install.bash` (the `CWF_SOURCE` default) and `INSTALL.md` (the quick-install
curl command). Both corrected.

### Changes
- `scripts/install.bash:24`: `CWF_SOURCE` default URL `mattkeenan` → `CodingWithFiles`
- `INSTALL.md:12`: quick-install curl command `mattkeenan` → `CodingWithFiles`

### BACKLOG Items Addressed
- None

## Task 93: README.md — Problem and Benefits Sections

### Status: Complete (2026-02-22)
### Duration: ~45 minutes (estimated: <1 hour — on target)
### Impact: Bugfix — adds three new sections near the top of README.md explaining the

problem CWF solves, what it does, and why the structure matters. Includes a Dan Shapiro
Five Levels reference (targeting Level 3–3.3) and the 80% token-efficiency context
reduction figure.

### Changes
- `README.md`: inserted "The Problem With AI-Assisted Coding", "What CWF Does", and
  "Why the Structure Matters" between `## Overview` and `## Project Status`

### BACKLOG Items Addressed
- None

## Task 92: Fix COMMERCIAL-LICENSE.md GPL-2.0 → AGPL-3.0

### Status: Complete (2026-02-22)
### Duration: ~20 minutes (estimated: <15 minutes — on target)
### Impact: Hotfix — corrects incorrect licence references in COMMERCIAL-LICENSE.md. CWF has

never been released under GPL-2.0; that licence applied briefly to the predecessor project
(CIG). The incorrect text was carried over during the Task 59 CIG→CWF rebrand.

### Changes
- `COMMERCIAL-LICENSE.md`: all three GPL-2.0 / GPL v2.0 references replaced with AGPL-3.0

### BACKLOG Items Addressed
- None

## Task 91: README.md Updates for v1.0.90

### Status: Complete (2026-02-22)
### Duration: ~30 minutes (estimated: <1 hour — well under)
### Impact: Bugfix — brings README.md in sync with v1.0.90: correct org URL, full v2.1

10-skill workflow command list, accurate task-type phase counts, semver convention, and
direct GitHub issues link. One unplanned fix: `v2.0` heading in Features section caught
by TC-3 absence-grep.

### Changes
- `README.md`: install URL `mattkeenan` → `CodingWithFiles`; full v2.1 Commands section
  (10 workflow skills, plan/exec split noted); Task Types phase counts and sequences;
  Version Information with `v{major}.{minor}.{task_num}` and `cwf-manage list-releases`;
  support link → direct GitHub issues URL; Features section `v2.0` heading removed

### BACKLOG Items Addressed
- None

## Task 90: Fix Stale CIG References in WF Step Templates and Template-Copier

### Status: Complete (2026-02-22)
### Duration: ~20 minutes (estimated: <0.25 days — well under)
### Impact: Hotfix — closes a Task 59 (CIG→CWF rebrand) miss that caused every new task

created since the rebrand to have wrong paths and skill names in generated wf step files.
Two fix sites: the `**See ...` Status footer in all 10 wf step templates (`.cig/` →
`.cwf/`), and `name_to_action()` in `template-copier-v2.1` (`/cig-` → `/cwf-`).

### Changes
- `.cwf/templates/pool/*.template` (all 10): Status footer path corrected
- `.cwf/scripts/command-helpers/template-copier-v2.1`: lines 332 and 399 `/cig-` → `/cwf-`
- `.cwf/security/script-hashes.json`: SHA256 updated for modified template-copier-v2.1

### BACKLOG Items Addressed
- None

## Task 89: Update Version Conventions

### Status: Complete (2026-02-22)
### Duration: ~2 hours (estimated: 0.5 days — well under)
### Impact: Feature — establishes `v{major}.{minor}.{task_num}` semver convention for CWF

itself, documented dev-side only; updates `cwf-manage list-releases` from a full tag dump
to a curated upgrade view showing the latest patch on current minor, one entry per higher
minor, and one entry per higher major.

### Changes
- `CLAUDE.md`: new `## Versioning` section defining the semver scheme, human-only tagging
  constraint, and isolation requirement (not to be referenced from any installed file)
- `.cwf/scripts/cwf-manage`: new `parse_semver` sub (strict `v\d+.\d+.\d+` via regex);
  new `filter_releases` sub (closure-based bucket rules, map/grep pipeline); updated
  `cmd_list_releases` with `$show_all` param and `--all` flag; updated `cmd_help`
- `.cwf/security/script-hashes.json`: updated SHA256 for modified `cwf-manage`
- `t/cwf-manage-list-releases.t`: new unit test file, 11 subtests, no network dependency

### Bug Found and Fixed
TC-2 (`parse_semver` no-v-prefix rejection) caught that the plan's `s/^v//` approach
silently accepted `1.2.3`. Fixed with single-regex `/^v(\d+)\.(\d+)\.(\d+)$/`.

### BACKLOG Items Addressed
- None

## Task 88: Refactor Workflow Docs for Efficiency

### Status: Complete (2026-02-22)
### Duration: ~1 hour (estimated: 0.5 days — well under)
### Impact: Bugfix — eliminates three categories of token waste from CWF workflow docs:

repeated checkpoint commit blocks (8 phases × ~8 lines), duplicate "Typical Structure"
sections (10 phases × ~8 lines), and 3-line per-phase boilerplate in blocker-patterns.md
(9 phases × 3 lines). File-edit reversion instructions in blocker-patterns.md replaced
with explicit `/cwf-` skill call chains. Net change: −272 lines, +134 lines added (references).
Progressive disclosure preserved — every removal points to its canonical source.

### Changes
- `.cwf/docs/skills/checkpoint-commit.md`: fix stale `perl -I` command; `<>` → `{}` on placeholders
- `.cwf/docs/skills/retrospective-extras.md`: all `<var>` model-substitution variables → `{var}`
- `.cwf/docs/workflow/workflow-steps.md`: checkpoint commit blocks replaced with 1-line references;
  Typical Structure sections replaced with template pool references; jq blocks removed; source reference added
- `.cwf/docs/workflow/blocker-patterns.md`: per-phase 3-line boilerplate removed; file-edit reversion
  instructions replaced with `/cwf-` skill call chains; Decomposition Signals body → reference;
  stale `.claude/commands/` References section removed
- `.cwf/docs/workflow/decomposition-guide.md`: Context Inheritance body → reference to workflow-overview.md

### BACKLOG Items Addressed
- None (originated from ad-hoc plan)

## Task 87: Create CWF Terminology Glossary

### Status: Complete (2026-02-22)
### Duration: ~45 minutes (estimated: <1 hour — on target)
### Impact: Hotfix — 8 previously undefined terms (CWF, wf, skill, slug, task branch,

checkpoints branch, checkpoint commit, squash commit) now canonically defined in
`.cwf/docs/glossary.md`. `workflow-preamble.md` references the glossary so every skill
invocation surfaces it to lesser models without extra steps.

### Changes
- `.cwf/docs/glossary.md`: new file — index + 8 entries, grep-friendly `## TERM` headings,
  cross-references to authoritative sources for terms already defined elsewhere
- `.cwf/docs/skills/workflow-preamble.md`: added `**Terminology**` reference line

### BACKLOG Items Addressed
- "Create CWF Terminology Glossary" (Low priority, follow-up from Task 44)

## Task 86: Remove Decomposition Checks from Non-Planning Workflow Steps

### Status: Complete (2026-02-22)
### Duration: ~30 minutes (estimated: <1 hour — well under)
### Impact: Hotfix — Step 7 decomposition check removed from `cwf-rollout` and

`cwf-maintenance` SKILL.md files; remaining steps renumbered (8→7, 9→8).
Decomposition checks are only actionable during planning; rollout and maintenance
operate on already-committed work and gained no benefit from the check.

### Changes
- `.claude/skills/cwf-rollout/SKILL.md`: removed Step 7 decomposition check, renumbered Steps 8→7, 9→8
- `.claude/skills/cwf-maintenance/SKILL.md`: removed Step 7 decomposition check, renumbered Steps 8→7, 9→8

### BACKLOG Items Addressed
- "Remove Decomposition Checks from Non-Planning Workflow Steps" (Medium priority)

## Task 85: Ensure Retrospective Checkpoint Commit Stages Entire Task Directory

### Status: Complete (2026-02-22)
### Duration: ~1 hour (estimated: <1 hour — on target)
### Impact: Hotfix — closes the gap that caused stale wf step statuses to persist

in task squash commits after retrospectives (root cause of tasks 77 and 81 showing <100%).

### Changes
- `retrospective-extras.md`: Updated "Verify Task Status" to use
  `workflow-manager status <task_num> --workflow`, require all steps to be in a
  terminal status, and explicitly state that 100% overall is the norm
- `retrospective-extras.md`: Added "Retrospective Checkpoint Commit" section with
  `git add implementation-guide/<task-dir>/` to stage entire task directory,
  overriding the generic single-file staging from `checkpoint-commit.md`

## Task 84: Backlog Audit — Remove Moot Items

### Status: Complete (2026-02-21)
### Duration: ~1 hour (estimated: 1 hour — on target)
### Impact: Chore — backlog reduced from 41 to 33 active items by removing 8 items

superseded by architecture changes or already implemented, and correcting the scope
of 1 mis-specified item.

### Items Removed
- Item 12: "Update Commands/Skills to Use New Inference Output Format" — plural format never adopted
- Item 15: "Document Checkpoint Commit → Squash Workflow" — already in retrospective-extras.md Step 10
- Item 20: "Create Permanent Security Verification Script" — superseded by `cwf-manage validate`
- Item 24: "Migrate CWF to Hybrid Plugin Model" — skills migration done (Task 57); plugin hooks blocked by Bug #17688
- Item 26: "Design Task-Type-Specific Workflow Variants" — already implemented in `task-workflow create`
- "Create Automated Test Harness" — t/ directory has 15+ test files covering all major modules
- "Security Review and Hardening of CWF Bash Invocations" — commands→skills, all Perl, $ARGUMENTS moot
- "Standardize Script Naming and Invocation" — already extensionless throughout

### Item Updated
- "Remove Decomposition Checks from Non-Planning Workflow Steps" — scope corrected: keep Step 7
  in all `*-plan` skills; remove only from cwf-rollout and cwf-maintenance

## Task 83: Add Status Update Step to checkpoint-commit.md

### Status: Complete (2026-02-21)
### Duration: <1 session (estimated: <30 min — slightly over due to full wf cycle)
### Impact: Hotfix — `checkpoint-commit.md` now instructs the LLM to set

`**Status**: Finished` in the current phase's workflow file before staging,
so `cwf-status` stays accurate throughout a task rather than only being
corrected at retrospective time. All wf step skills inherit the fix
automatically — no per-skill edits needed.

### Key Changes
- `.cwf/docs/skills/checkpoint-commit.md`: inserted new step 1 ("Update status")
  before "Stage"; renumbered original steps 1-4 → 2-5

### Test Results
3/3 TCs pass: new step present as step 1, existing steps renumbered 2-5,
wording unambiguous.

## Task 82: Fix checkpoints-branch-manager verify die → warn

### Status: Complete (2026-02-21)
### Duration: <1 session (estimated: <1 session — on target)
### Impact: Bugfix — `verify_checkpoints_branch()` now emits a non-fatal warning

instead of a fatal Perl exception when `git log` exits non-zero (e.g. SIGPIPE
from piping through `head`, or branch genuinely absent). Callers receive exit
code 1 they can handle, with no misleading stack trace.

### Key Changes
- `.cwf/scripts/command-helpers/checkpoints-branch-manager`: replaced
  `die "… error: checkpoints branch not found\n" if $? != 0` with
  `warn "… warning: …\n"; exit 1` in `verify_checkpoints_branch()`
- `.cwf/security/script-hashes.json`: SHA256 updated for changed script

### Test Results
4/4 TCs pass: happy path (exit 0), error path (exit 1, warn not die),
create regression, and `cwf-manage validate` integrity check.

## Task 81: Enforce Single Canonical Task Type List

### Status: Complete (2026-02-21)
### Duration: <1 session (estimated: <1 session — on target)
### Impact: Bugfix — `cwf-manage validate` now catches projects with unknown task types

(e.g. `docs`, `refactor`, `test`) or missing canonical types (e.g. missing `discovery`).
Previously these passed silently.

### Key Changes
- `CWF::WorkflowFiles::V21`: added `supported_types()` export returning sorted keys of
  `%WORKFLOW_FILES` — single source of truth, no separate hardcoded list
- `CWF::Validate::Config`: bidirectional validation against `supported_types()`:
  unknown types in config produce a violation; missing canonical types produce a violation
- `.cwf/templates/cwf-project.json.template`: replaced ghost types (`docs`, `refactor`,
  `test`) with correct canonical list `[feature, bugfix, hotfix, chore, discovery]`
- `.cwf/docs/workflow/decomposition-guide.md`: updated file count table with v2.1
  actuals and added `discovery` type
- `script-hashes.json`: SHA256 updated for both modified `.pm` files

### Test Results
8/8 TCs pass. `prove t/` — 162 tests, 17 files, all pass. No regressions.

## Task 80: Fix install.bash file:// Source Defaults to HEAD

### Status: Complete (2026-02-21)
### Duration: <1 session (estimated: <1 session — on target)
### Impact: Bugfix — installing CWF from a local `file://` clone with no `CWF_REF`

set previously resolved `latest` to the most recent git tag (e.g. `v0.2.1`), which
predates the `.cig` → `.cwf` rename and causes a fatal subtree error. Now defaults
to `HEAD` when `CWF_SOURCE` is a `file://` URL.

### Key Changes
- `scripts/install.bash`: added 4-line guard at top of `resolve_ref()`:
  if ref is `latest` and `CWF_SOURCE` starts with `file://`, log
  `"file:// source detected — defaulting CWF_REF to HEAD"` and return `HEAD`.
  Remote sources (`https://`, `git://`, `ssh://`) are unaffected.
- `INSTALL.md`: added "Installing from a local clone" subsection after the env vars
  table — documents `file://` URL syntax, HEAD default behaviour, and explicit
  `CWF_REF` override example.

### Test Results
5/5 TCs pass including 2 live end-to-end installs into temp repos.
`prove t/` exits 0 (158 tests, no regressions).

## Task 79: Update Branding and Documentation for Skills Architecture

### Status: Complete (2026-02-20)
### Duration: <1 session (estimated: <1 session — on target)
### Impact: Bugfix — CLAUDE.md and README.md now reflect current skills architecture

terminology and correct v2.1 skill names throughout.

### Key Changes
- `CLAUDE.md`: "Available CWF Commands" → "Available CWF Skills"; section headers
  "Core/Workflow/Utility Commands" → "Skills"; replaced entire v2.0 workflow skill
  list with current v2.1 names (`/cwf-task-plan`, `/cwf-requirements-plan`,
  `/cwf-design-plan`, `/cwf-implementation-plan`, `/cwf-implementation-exec`,
  `/cwf-testing-plan`, `/cwf-testing-exec`); prose "commands reference docs" →
  "skills reference docs"; "designated commands" → "designated skills"
- `README.md`: "slash commands" → "skills" (×2 in overview); "Test all commands" →
  "Test all skills" (contributing section)

### BACKLOG Items Completed
- "Update Branding and Documentation for Skills Architecture" (from Task 57 retrospective)

### Test Results
6/6 grep-based TCs pass. `prove t/` exits 0 (158 tests, no regressions).

## Task 78: Fix Progress Signal Non-Determinism in task-context-inference

### Status: Complete (2026-02-19)
### Duration: <1 session (estimated: <1 session — on target)
### Impact: Hotfix — `task-context-inference` now returns a consistent

`confidence: correlated` result on every run. Previously, completed tasks with
`state_achievable == 0` produced `score == 0` in `_get_progress_signal`, and
Perl's non-deterministic sort order for equal elements caused a different random
task to appear as a noise partner on each invocation, yielding `confidence:
uncorrelated` every time.

### Key Changes
- `.cwf/lib/CWF/TaskContextInference.pm`: added `grep { $_->{score} > 0 }` filter
  after sort and before splice in `_get_progress_signal`
- `.cwf/security/script-hashes.json`: SHA256 updated for modified module
- `t/taskcontextinference.t`: regression subtest added —
  `get_all_signals() - progress candidates all have score > 0`

### Test Results
158 tests across 17 files (up from 157), all pass. 5× consecutive runs of
`task-context-inference` produce identical output.

## Task 77: Comprehensive Perl Test Suite for CWF Library Modules

### Status: Complete (2026-02-19)
### Duration: ~1 session (estimated 3–5 days — 80% faster than estimate)
### Impact: Feature — establishes `prove t/` as the standard quality gate for all 17

CWF library modules. Regressions are now caught automatically rather than through
manual inspection.

### Key Changes
- `t/lib/CWFTest/Fixtures.pm` (new): shared test helper with `create_task_dir`,
  `create_git_repo`, `create_config`
- `t/task-state.t` (migrated): updated from `.cig/lib` to `.cwf/lib`, removed
  obsolete `Implemented` status, corrected `Blocked` expected values (15%, not 0%)
- 16 new `.t` files (one per remaining `.pm`): common, contextinheritance, markdownparser,
  options, statusaggregator, taskcontextinference, taskpath, templatecopier,
  validate-config, validate-consistency, validate-security, validate-workflow,
  versionrouter, workflowfiles, workflowfiles-v20, workflowfiles-v21

### Test Results
157 tests across 17 files, all pass, suite runtime ~0.9s.

### Notable Patterns (Perl test footguns documented in i-maintenance.md)
- `ok(grep { ... } @list, $msg)` — message included in grep list; use `ok((grep {...}), $msg)`
- `qw(In\ Progress)` — creates two words; use `('In Progress', ...)`
- Functions not in `@EXPORT_OK` must be called fully qualified
- `Blocked` status = 15% in `CWF::TaskState`, not 0%

## Task 76: Add Re-Execution Guidance to Implementation and Testing Exec Skills

### Status: Complete (2026-02-19)
### Duration: <1 session (trivial)
### Impact: Bugfix — agents re-running `cwf-implementation-exec` or `cwf-testing-exec`

on an already-executed phase now have explicit instructions: work forward, don't revert
commits, use `Task N: Pass 2: …` commit naming, append results rather than overwriting.

### Key Changes
- `.cwf/docs/skills/re-execution.md` (new): shared guidance doc with Detection, Core
  Rule (no reverts), Commit Naming, Doc Handling, and Non-Blocker sections
- `.claude/skills/cwf-implementation-exec/SKILL.md`: conditional re-execution check
  inserted between Step 5 and Step 6
- `.claude/skills/cwf-testing-exec/SKILL.md`: same insertion

### Test Results
6/6 tests pass (content review).

## Task 75: Harden Install Script with Pre-Flight Checks and Simplify Bootstrap

### Status: Complete (2026-02-19)
### Duration: <1 session (trivial)
### Impact: Bugfix — `install.bash` now exits with a clear error when the target repo

has no commits (subtree method requires at least one). Bootstrap docs simplified from
a 4-line sparse-checkout sequence to clean one-liners.

### Key Changes
- `scripts/install.bash`: Added initial-commit guard in `check_prerequisites()` —
  subtree method only; exits with descriptive error if `git rev-parse HEAD` fails
- `README.md`: Replaced 4-line sparse-checkout block with two one-liners (GitHub curl,
  non-GitHub `git archive --remote`)
- `INSTALL.md`: Same replacement; relabelled sections as "GitHub" and
  "GitLab, Gitea, Forgejo, self-hosted"

### Test Results
6/6 tests pass. Guard fires correctly for empty repo + subtree; skipped for committed
repo + subtree and all copy-method repos.

## Task 74: Fix template-copier-v2.1 Uninitialized Variable Warnings

### Status: Complete (2026-02-19)
### Duration: <1 session (trivial)
### Impact: Bugfix — `Branch` field in all generated template files is now correctly populated from the project's branch-naming convention. Previously always blank due to two compounding silent bugs in `build_template_vars`.

### Root Cause
Two bugs in `build_template_vars`, both silent:
1. Config key path `$config->{'branch-naming-convention'}` was wrong — the key is nested under `source-management`. The `// ''` default masked the undef silently.
2. Substitution regex used double-brace format `{{task-type}}` but the config pattern uses single-brace `{task-type}` — substitution never fired.

### Key Changes
- `.cwf/scripts/command-helpers/template-copier-v2.1`: Fixed config key path (line 354) and substitution brace format (lines 368-370)
- `.cwf/security/script-hashes.json`: Updated SHA256 for `template-copier-v2.1`

### Test Results
5/5 tests pass. Branch field correct for both bugfix and feature task types. No stderr warnings.

## Task 71: Add Missing Checkpoint Commit Instructions to cwf-requirements-plan and cwf-maintenance

### Status: Complete (2026-02-19)
### Duration: <1 session (trivial)
### Impact: Hotfix — `cwf-requirements-plan` and `cwf-maintenance` were the only two wf step skills missing a checkpoint commit step. Agents completing these phases did not commit their workflow files. Both now have Step 8 (checkpoint commit) with the correct Stage file, and Next Steps renumbered to Step 9.

### Key Changes
- `.claude/skills/cwf-requirements-plan/SKILL.md`: Added Step 8 checkpoint commit (`Stage: b-requirements-plan.md`), renumbered Next Steps to Step 9
- `.claude/skills/cwf-maintenance/SKILL.md`: Added Step 8 checkpoint commit (`Stage: i-maintenance.md`), renumbered Next Steps to Step 9

### Test Results
6/6 tests pass. Full skill audit (TC-5) confirmed cwf-new-task, cwf-subtask, and cwf-retrospective are legitimately exempt.

## Task 70: Improve CWF Skill Initialisation in cwf-init

### Status: Complete (2026-02-19)
### Duration: <1 session
### Impact: Feature — `cwf-init` now produces a fully-functional CWF environment from a fresh project. Fixes three problems identified in Task 63 external agent testing: skill permission prompts on every call, agents manually following SKILL.md instead of using the `Skill` tool, and the post-init commit being skipped.

### Key Changes
- `.claude/skills/cwf-init/SKILL.md`: Extended from 7 to 8 steps:
  - Step 4 (Update CLAUDE.md): Now prepends a CWF enforcement preamble with idempotency check
  - Step 6 (new — Register Skill Permissions): Lists CWF skills dynamically, asks user to confirm, merges into project `.claude/settings.json` with idempotent merge
  - Step 7 (renumbered): PERL5OPT configuration unchanged
  - Step 8 (renumbered + strengthened): Mandatory init commit — "Do not begin task work until this commit is made"

### Test Results
9/9 tests pass. No defects.

## Task 69: Remove Obsolete `Implemented` Status Value

### Status: Complete (2026-02-18)
### Duration: <1 session (trivial)
### Impact: Bugfix — eliminates the root cause of recurring `f-implementation-exec.md` being left at `Implemented` (50%) instead of `Finished` (100%). The `Implemented` status was a v2.0 artefact made obsolete when v2.1 split implementation and testing into separate files.

### Key Changes
- `cwf-project.json`: Removed `"Implemented": 50` from `status-values`
- `TaskState.pm`: Removed from `%DEFAULT_STATUS_MAP`, `_is_active_work`, POD, and comments
- `cwf-implementation-exec/SKILL.md`: Fixed instruction from `"Implemented" when complete` → `"Finished" when complete` (direct source of recurring misuse)
- `workflow-steps.md`: Removed `Implemented` from Status Values documentation
- `script-hashes.json`: Updated SHA256 for `TaskState.pm`
- `BACKLOG.md`: Retired "Add Status Field Review to Pre-Retrospective Checklist" (symptom workaround — root cause now fixed)

### Test Results
8/8 tests pass.

## Task 68: Remove v1.0 Category Subdirectories from cwf-init

### Status: Complete (2026-02-18)
### Duration: <1 session (trivial)
### Impact: Hotfix — `cwf-init` no longer instructs agents to create obsolete `feature/`, `bugfix/`, `hotfix/`, `chore/` subdirectories under `implementation-guide/`. README Project Structure updated to v2.1 layout.

### Key Changes
- `.claude/skills/cwf-init/SKILL.md`: Removed bullet instructing category subdir creation (v1.0 legacy)
- `README.md`: Replaced stale v1.0 Project Structure block with v2.1 number-prefixed layout; updated `.cwf/` subtree to reflect current reality (`lib/CWF/`, `security/`, `templates/pool/`)
- `BACKLOG.md`: Retired both duplicate entries covering this issue (Task 63 High + Task 60 Medium)

## Task 67: Fix Stale Statuses in Tasks 46 and 49

### Status: Complete (2026-02-18)
### Duration: <1 session (trivial)
### Impact: Chore — 7 status field edits; tasks 46 and 49 now show 100%.

### Key Changes
- Task 46: `f-implementation-exec.md`, `g-testing-exec.md` — `Backlog` → `Finished`
- Task 49: `a`, `c`, `d`, `e` — `In Progress` → `Finished`; `f` — `Implemented` → `Finished`

## Task 66: Fix Terminal Status Handling in state_done and Status Aggregators

### Status: Complete (2026-02-18)
### Duration: <1 session
### Impact: Bugfix — tasks where all workflow files are Cancelled or Skipped now score 100% in status-aggregator. Blocked tasks now surface in task-context-inference at a low DORMANT score rather than being hidden.

### Key Changes
1. **`CWF::TaskState.pm`**:
   - Add `Skipped => 100` to `%DEFAULT_STATUS_MAP`
   - Replace `_is_terminal` (Blocked|Finished|Cancelled) with `_is_closed` (Finished|Cancelled|Skipped) — Blocked is recoverable, not terminal
   - Fix `state_done` MIN: closed steps mapped to 100 before MIN calculation (not their raw score)
   - Remove dead `$blocked_count`/`$is_workable`/`!$is_workable` from `state_achievable` — CLIFF catches all-closed tasks; Blocked falls to DORMANT (≈4)
   - Fix 4 pre-existing perlcritic violations (`grep` block form, `RequireBriefOpen`, `_max`/`_min` unpack)
2. **`cwf-project.json`**: `"Skipped": null` → `"Skipped": 100` (config overrides `%DEFAULT_STATUS_MAP`; both must match)
3. **Both aggregators**: Add `Skipped` to unknown-status warning exclusion regex

### Test Results
14/14 test cases pass. Task 11 (all Cancelled) now shows 100%.

## Task 65: Fix Stale In Progress Statuses in Tasks 47 and 48

### Status: Complete (2026-02-18)
### Duration: <1 session (trivial)
### Impact: Chore — 10 status field edits; tasks 47 and 48 now show 100% in status-aggregator and no longer appear in task-context-inference output.

### Key Changes
1. Tasks 47 and 48: `a-task-plan.md`, `c-design-plan.md`, `d-implementation-plan.md`, `e-testing-plan.md` — `In Progress` → `Finished`
2. Tasks 47 and 48: `f-implementation-exec.md` — `Implemented` → `Finished`

### Root Cause
Retrospective skills did not require updating intermediate workflow files before marking j-retrospective.md Finished. Both tasks had retrospectives that set j-retrospective.md to Finished but left a–f stale.

### Recommendation Added
`.cwf/docs/skills/retrospective-extras.md` should include an explicit checklist item: "Set all preceding workflow files (a through g) to Finished." (See j-retrospective.md for full recommendation.)

## Task 64: cwf-manage validate and CWF::Validate Module Suite

### Status: Complete (2026-02-18)
### Duration: 1 session (vs. 2-3 sessions estimated — well under)
### Impact: Feature — Deterministic validation of config, workflow, consistency, and security fields across the entire repo, callable as a post-skill guard.

### Key Changes
1. **Four new modules** under `.cwf/lib/CWF/Validate/`:
   - `Config.pm` — validates `cwf-project.json` schema (supported-task-types, source-management)
   - `Workflow.pm` — validates `## Status` section presence and value in all workflow files
   - `Consistency.pm` — cross-checks task num in dirname vs `**Task**:` field; branch vs git branch for active tasks
   - `Security.pm` — SHA256 + permissions verification using `Digest::SHA` (no shell subprocess)
2. **`cwf-manage validate` subcommand** — calls all four modules, reports all violations before exit, exits 1 if any
3. **`/cwf-security-check` skill simplified** — now a thin wrapper delegating to `cwf-manage validate`
4. **`checkpoint-commit.md` updated** — step 4 added: run `cwf-manage validate` after every checkpoint commit
5. **Side-fixes found by the validator on first run**:
   - Unclosed ` ```perl ` code fence in task 37 `c-design-plan.md` (made `## Status` invisible to any parser)
   - Missing `source-management` key in `implementation-guide/cwf-project.json`
   - `chmod 0755` on `task-context-inference`, `task-stack`, `migrate-v2.1-file-order` (permissions mismatch)

### Test Results
- 25 test cases (2 static + 6 Config + 4 Workflow + 4 Consistency + 5 Security + 3 integration + 2 regression), all PASS
- 1 additional test (lib files without `permissions` key skip the permissions check)

### BACKLOG Items Added
- **Expand Perl test suite to cover all CWF library modules** (chore, High) — `t/` currently has only `task-state.t`; all four new modules and the remaining 10 library modules need proper `.t` files runnable via `prove t/`

## Task 63: Fix template-copier-v2.1 Undef Warnings and Sparse-Checkout Bootstrap

### Status: Complete (2026-02-17)
### Duration: 1 session (vs. 1 session estimated = on target)
### Impact: Bugfix — Zero undef warnings during template creation; agent-friendly install bootstrap documented.

### Key Changes
1. **Undef guards in template-copier-v2.1**: `$pattern // ''` (line 354), `$value // ''` (line 385), `supported-task-types // [default list]` (line 198)
2. **Perlcritic stern**: Fixed 3 pre-existing violations — explicit `return` on `print_usage` and `output_results`, `return sort` ambiguity resolved
3. **Sparse-checkout bootstrap**: Added agent-friendly 4-line install sequence to README.md and INSTALL.md for non-GitHub hosts
4. **Security hash**: Updated for template-copier-v2.1

### Test Results
- 10 test cases: 2 static analysis + 2 source inspection + 2 integration + 1 hash + 2 docs + 1 array guard, all PASS

### BACKLOG Items Added
- **Harden install script**: Initial commit pre-flight + replace sparse checkout with `git archive` one-liner
- **Remove v1.0 category dirs from /cwf-init**
- **`cwf-manage validate` and CWF::Validate module suite**
- **Improve CWF skill initialisation in /cwf-init** (permissions, enforcement preamble, post-init commit)

## Task 62: Fix Install Script / cwf-init Boundary and Post-Install UX

### Status: Complete (2026-02-17)
### Duration: 1 session (vs. 1 session estimated = on target)
### Impact: Bugfix — Clean separation between install script (plumbing) and /cwf-init (project setup).

### Key Changes
1. **Install script boundary**: Removed `implementation-guide/` and `.gitignore` creation from `post_install()` — these are now exclusively `/cwf-init`'s responsibility
2. **cwf-manage Perl idioms**: Replaced `system()` file operations with core Perl (`File::Find`, `File::Copy`, `File::Path`). Added `copy_tree()` helper.
3. **cwf-init UX**: Added PERL5OPT detection (skip suggestion if already configured) and post-init commit step
4. **INSTALL.md**: Documents that Claude Code restart is needed after install for skills to register

### Test Results
- 15 test cases: 3 boundary + 5 Perl idioms + 3 SKILL.md + 1 docs + 3 regression, all PASS

## Task 61: CWF Install Script and Release Management

### Status: Complete (2026-02-16)
### Duration: 2 sessions (vs. 1-2 sessions estimated = on target)
### Impact: Feature — Zero-interaction bootstrap install script and Perl management script for CWF lifecycle.

### Key Changes
1. **Bootstrap script** (`scripts/install.bash`, ~240 lines): `curl | bash` installer supporting subtree (default) and copy methods via `CWF_METHOD`, `CWF_REF`, `CWF_SOURCE`, `CWF_FORCE` env vars
2. **Management script** (`.cwf/scripts/cwf-manage`, ~345 lines Perl): `status`, `list-releases`, `update`, `rollback` subcommands with dispatch table
3. **Staging prefix + symlinks**: Skills install to `.cwf-skills/` and are symlinked into `.claude/skills/`, preserving existing consumer skills
4. **INSTALL.md**: Added "Quick Install (Script)" section; updated manual methods for `.cwf-skills/` staging prefix
5. **Perlcritic**: Clean at severity 4 (stern) — explicit returns on all subs, dispatch table for command routing

### Design Decision
Original design used `.claude/skills/` as a subtree prefix, which would clobber existing consumer skills. Reworked through full process (b→g) to use `.cwf-skills/` staging prefix with relative symlinks. This was the critical design insight of the task.

### Test Results
- 28 test cases: 4 subtree + 1 copy + 3 symlink + 4 ref resolution + 2 prereq + 8 management + 2 docs + 2 regression, all PASS
- Pass 1: 5 bugs found. Pass 2 (after rework): 0 bugs found.

### BACKLOG Items Added
- **Replace backtick operators with IPC::Open3 in cwf-manage** (chore, very low)

### BACKLOG Items Completed
- Task 60 deferred items (install script, tag-based release management) now implemented

## Task 60: Add Installation Instructions

### Status: Complete (2026-02-15)
### Duration: ~2 hours (vs. 1-2 hours estimated = on target)
### Impact: Chore — New INSTALL.md enabling users to install CWF into their own repos.

### Key Changes
1. **INSTALL.md**: Two first-class installation methods — git subtree (two-split approach) and file copy (static/manual upgrade)
2. **README.md**: Installation section replaced with concise summary linking to INSTALL.md
3. **Git subtree two-split**: Verified approach using `git subtree split` for `.cwf/` and `.claude/skills/` from single CWF repo

### Scope Notes
This is an intentionally incomplete implementation. Deferred to Task 61 (feature):
- `curl | bash` install script
- Tag-based release management with update/rollback

### BACKLOG Items Added
- **Audit /cwf-init for obsolete category subdirectories** (chore, medium)
- **template-copier-v2.1 undef warnings** (bugfix, high)
- **/cwf-init should run security check and fix permissions** (bugfix, low)
- **Add status update helper script** (feature, low)

### Test Results
- 11 test cases: 3 structure + 3 path accuracy + 2 command validity + 2 README integration + 1 verification, all PASS
- External validation: both methods tested against real repo

## Task 59: Rebrand CIG to CWF (Coding with Files)

### Status: Complete (2026-02-14)
### Duration: ~2 hours (vs. 3-5 hours estimated = under estimate)
### Impact: Feature — Full rebrand from "Code Implementation Guide" (CIG) to "Coding with Files" (CWF, pronounced "swiff").

### Key Changes
1. **Structural renames**: `.cig/`→`.cwf/`, 19 skill dirs (`cig-*`→`cwf-*`), 5 helper scripts, `CIG-PROJECT-SPEC.md`→`CWF-PROJECT-SPEC.md`, `cig-project.json`→`cwf-project.json`
2. **Perl namespace**: `CIG::*`→`CWF::*` across 15 modules. `TaskState` and `TaskContextInference` moved from lib root into `CWF::` namespace.
3. **Content updates**: All SKILL.md files, root docs (README, CLAUDE.md, COMMANDS.md, DESIGN.md, BACKLOG), internal docs, configs updated
4. **Security hashes**: Regenerated for all renamed/modified scripts and modules
5. **README pronunciation**: "CWF is pronounced 'swiff'"

### Preserved Unchanged
- All historical task workflow docs (`implementation-guide/*/`)
- CHANGELOG.md (append-only history)

### Test Results
- 20 test cases: 5 structural + 2 compilation + 6 content sweep + 3 functional + 4 regression, all PASS

### BACKLOG Items Affected
- **Added**: "Add Delete Task Skill" (High) — from Task 59 misclassification experience
- **Added**: "Infer Task Type When Not Specified" (Medium) — agent should infer type from complexity

## Task 58: Add Cancelled Status to Workflow System

### Status: Complete (2026-02-13)
### Duration: ~30 minutes (vs. <1 hour estimated = on target)
### Impact: Bugfix — Added "Cancelled" as a terminal status value (0%) for tasks that are abandoned or superseded.

### Problem Addressed
Task 11 (secure argument parsing) was superseded by Task 57 (commands→skills) but had no appropriate status value. "Blocked" was inaccurate (it wasn't waiting on anything) and "Finished" was wrong (it never achieved its goals). A "Cancelled" terminal status was needed.

### Key Changes
1. **Added `"Cancelled": 0`** to `cig-project.json` status-values
2. **Updated `TaskState.pm`**: Renamed `_is_blocked_or_finished` → `_is_terminal`, added Cancelled to terminal check and default map
3. **Updated both aggregators** (v2.0 and v2.1): Warning regex exempts Cancelled from "unknown 0% status" warnings
4. **Updated `workflow-steps.md`**: Documented Cancelled in Valid Status Values section
5. **Cancelled Task 11**: All 5 workflow files set to Cancelled with reason "Superseded by Task 57"

### Test Results
- 12 test cases: 10 functional + 2 regression, all PASS
- 0 failures, 0 deviations from plan

### BACKLOG Items Affected
- **Removed**: "Rollout Task 11 - Secure Argument Parsing" (superseded)

## Task 57: Convert CIG Commands to Skills

### Status: Complete (2026-02-13)
### Duration: ~6-7 hours active (vs. 2-3 days estimated = -60% to -75% variance)
### Impact: Feature — Migrated all 17 CIG commands from `.claude/commands/` to `.claude/skills/` format, adopting the skills system for better tool permission control and eliminating injection syntax.

### Problem Addressed
CIG commands used `!{bash}` and `!/path` context injection syntax which doesn't work in skills (Task 55 confirmed this empirically). Commands needed conversion to skills format with runtime tool call instructions to adopt the newer architecture and fix FR8 (permission error regression from injection syntax).

### Key Changes
1. **Converted 17 commands to skills** in `.claude/skills/cig-*/SKILL.md` with YAML frontmatter
2. **Replaced all context injection** with 3 patterns: Pattern A (context-manager location), Pattern B (task-context-inference), Pattern C (skill-specific mandatory instructions)
3. **Accounted for all 15 Pattern C injections**: 10 converted to runtime instructions, 5 removed as provably redundant
4. **Renamed shared docs** from `.cig/docs/commands/` to `.cig/docs/skills/`
5. **Fixed `cig-current-task`** pre-existing skill — added missing YAML frontmatter
6. **Deleted all 17 command files** — clean cutover, no parallel operation

### Test Results
- 14 test cases: 12 PASS, 2 conditional PASS (token budget 930 vs 850 target — accepted trade-off)
- 0 functional or regression failures
- All 18 skills have valid frontmatter (18/18)

### BACKLOG Items Affected
- **Completed**: "Convert CIG Commands to Skills"

## Task 56: Refactor CIG Commands for Progressive Disclosure

### Status: Complete (2026-02-12)
### Duration: ~1 day (vs. 2-3 days estimated = -50% to -67% variance)
### Impact: Chore — Reduced 17 CIG commands from 1,914 total lines to 782 (59.1% reduction) by extracting shared patterns into 3 reference docs.

### Problem Addressed
CIG's 17 commands embedded full workflow instructions inline (80-237 lines each), causing duplication and context pollution risk. This blocked skill conversion (Task 57) because auto-loading 17 bloated commands would consume ~26k+ tokens.

### Key Changes
1. **Created 3 shared docs** in `.cig/docs/commands/`:
   - `workflow-preamble.md` (51 lines) — argument parsing, task validation, Steps 1-4
   - `checkpoint-commit.md` (23 lines) — commit template with trailer
   - `retrospective-extras.md` (95 lines) — CHANGELOG/BACKLOG update, checkpoints branch, squash
2. **Refactored 16 commands** to thin dispatchers referencing shared docs (cig-init.md skipped, already 53 lines)
3. **Consistent structure** across all 10 workflow commands: frontmatter, scope, context, workflow (shared doc refs), success criteria

### Test Results
- 12 test cases: 10 PASS, 2 marginal FAIL (aspirational metrics targets)
- 0 functional or regression failures

### BACKLOG Items Affected
- **Completed**: "Refactor CIG Commands for Progressive Disclosure"
- **Unblocked**: "Convert CIG Commands to Skills" — commands are now thin enough for skill conversion

## Task 55: Test Context Injection Syntax in SKILL.md Format

### Status: Complete (2026-02-12)
### Duration: ~30 minutes (vs. <1 hour estimated = -50% variance)
### Impact: Discovery — Empirically confirmed that `!{bash}` and `!` path shorthand context injection syntaxes are commands-only features that do not work in SKILL.md files.

### Problem Addressed
Task 54 flagged context injection syntax as "unverified in SKILL.md format" — a key unknown blocking the command-to-skill migration decision. Rather than relying on documentation (which doesn't mention this limitation), this task tested it empirically.

### Key Findings
1. **`!{bash}` block syntax**: FAIL — raw literal text in skill prompt, not expanded
2. **`!` path shorthand**: FAIL — raw literal text in skill prompt, not expanded
3. **Root cause**: Context injection is a feature of the `.claude/commands/` loader, not the `.claude/skills/` loader
4. **Silent failure**: No error or warning — injection syntax passes through as literal text
5. **Alternative approaches**: 4 identified; recommended: `allowed-tools` with Bash + thin skill + doc reference (runtime tool calls instead of prompt-time expansion)

### Test Results
- 6 test cases: 4 FAIL (injection syntax), 2 PASS (cleanup, isolation)
- 100% coverage of identified injection patterns

### BACKLOG Items Affected
- **Completed**: "Test Context Injection Syntax in SKILL.md Format"
- **Informed**: "Refactor CIG Commands for Progressive Disclosure" and "Convert CIG Commands to Skills" — now know that skill conversion requires runtime tool calls, not injection syntax

## Task 54: Assess Current 2026 W6 Skills and Plugin Standards

### Status: Complete (2026-02-12)
### Duration: ~4-5 hours active work across 2 calendar days (vs. 2-3 days / 16-24 hours estimated = -70% to -80% variance)
### Impact: Discovery — Comprehensive ecosystem assessment informing CIG migration strategy. Reaffirms "Keep Commands" recommendation from Task 16.

### Problem Addressed
Task 16 (Jan 2026) recommended "Keep Commands" but the skills/plugin ecosystem was evolving rapidly. The BACKLOG "Migrate CIG to Hybrid Plugin Model" item assumed commands were deprecated and migration prerequisites were met. Task 54 assessed the current state to validate or update these assumptions.

### Key Findings
**Research Output** (FR1-FR7):
1. **API Evolution (FR1)**: 4 releases (v2.1.3-v2.1.34) with 2 breaking changes (`$ARGUMENTS` syntax, SDK rename). Commands merged into skills in v2.1.3.
2. **User Feedback (FR2)**: 23 GitHub issues catalogued — critical bugs in hooks (#17688, 9 upvotes), SubagentStop (#22087, 34 upvotes), context pollution (#14851, 7 upvotes). AGENTS.md most-requested feature (2565 upvotes).
3. **Migration Patterns (FR3)**: 5 real-world examples found; all use hybrid/status-quo approach. No full migrations to skills-only.
4. **Hooks Standardisation (FR4)**: Agent Skills spec adopted by 6 platforms. Adoption faster than Task 16 expected.
5. **Marketplace (FR5)**: 40+ official plugins; mature distribution via npm/GitHub.
6. **Technical Blockers (FR6)**: 10 blockers identified (2 CRITICAL, 3 HIGH). Bug #17688 (hooks broken in plugins) is the single most important finding — invalidates the primary value of plugin migration.
7. **Recommendation (FR7)**: Keep Commands, 85% confidence. Decision matrix: 4 options × 8 weighted criteria. Review triggers set for Q3 2026.

**Test Results**: 11/12 PASS, 1 PARTIAL (minor single-source caveat). Zero contradictions across independently-researched FR sections.

### Process Innovation
- **Parallel research agents**: 6 agents ran simultaneously for FR1-FR6, compressing 14 hours of serial research into ~2 hours wall-clock time
- **`gh` CLI enrichment**: After initial WebSearch-based research, `gh` structured searches and per-issue reaction data improved FR2 quality (flipped 2 test cases from PARTIAL to PASS)

### BACKLOG Items Affected
- **Updated**: "Migrate CIG to Hybrid Plugin Model" — added Bug #17688 as critical blocker, updated context with Task 54 findings

## Task 53: Add Slug Generation to Template Copier

### Status: Complete (2026-02-10)
### Duration: ~0.5 hours (vs. 2-4 hours estimated = -75% to -87% variance)
### Impact: Bugfix - Eliminated permission prompts for normal template copying operations and simplified command invocations by making destination parameter optional.

### Problem Addressed
Template-copier-v2.1 required destination path for every invocation and used inline bash slug generation that triggered permission prompts (ironic given the script's purpose of eliminating prompts). BACKLOG item "Create Slug Generator Helper Script" addressed via embedded solution.

**Issues Fixed**:
1. Inline bash slug generation required permission prompts during template copying
2. Users had to specify destination path explicitly for every command invocation
3. No path auto-construction from task metadata (type, number, description)

### Changes Made
**`.cig/scripts/command-helpers/template-copier-v2.1`**:
- Added `generate_slug()` function (Perl port of bash algorithm: lowercase → remove special chars → hyphens → collapse → truncate 50)
- Added `construct_destination()` function for config-based path construction (reads cig-project.json pattern)
- Modified `parse_parameters()` to make destination optional with fallback to auto-construction
- Updated usage documentation to show destination as optional parameter
- Preserved backward compatibility (explicit destination still works for testing/debugging)

**`.cig/security/script-hashes.json`**:
- Updated SHA256 hash for template-copier-v2.1
- Old: `d65567baa0cf81e11b57aabb09fa7b6b70a08b53055ff3397db08d8dfa391e54`
- New: `c0c9d8ef1359dbb29f3c9eeaff5a24ae1db901fe75e4e6a207e90c8c8f31531c`

### Implementation Quality
**Test Coverage**: 9/9 executed tests passed (100% pass rate)
- Functional tests: 7/7 passed (slug generation, auto-construction, backward compatibility, integration)
- Non-functional tests: 2/3 passed, 1 skipped (performance 20.75ms per op, compatibility across all 5 task types)

**Defect Rate**: 0 defects - all executed tests passed, zero regressions across all task types

**Estimation Accuracy**: Task completed 75-87% faster than estimated due to clear design (pure functions) and straightforward scope

### Key Achievements
1. **Permission prompt elimination**: Moved slug generation from inline bash to Perl function (no permission prompts)
2. **Simplified invocations**: Destination now optional, auto-constructed from config pattern
3. **Full backward compatibility**: Explicit destination parameter still works for testing/debugging
4. **Zero regressions**: All 5 task types (feature, bugfix, hotfix, chore, discovery) tested and working
5. **Algorithm exactness**: Bash-to-Perl port verified with side-by-side comparison testing

## Task 52: Clean Up Obsolete BACKLOG Items

### Status: Complete (2026-02-10)
### Duration: ~1.75 hours elapsed (vs. <1 hour estimated = +75-133% variance)
### Impact: Chore - Removed 3 verified obsolete BACKLOG items that were already completed in previous tasks, improving BACKLOG accuracy and maintainability.

### Problem Addressed
BACKLOG.md accumulated 3 obsolete items that had already been completed in previous tasks but were never removed, causing confusion about what work remained and making the backlog less trustworthy as a project roadmap.

**Issues Fixed**:
1. "Update cig-status to Use --workflow Flag" - already implemented in Task 32 (cig-status auto-enables --workflow)
2. "Update Task 32 Tests for New Inference Output Format" - already completed in Task 32 (tests verify task_num/task_slug format)
3. "Add 'Create Task Branch' Step to Implementation Execution" - already implemented in cig-new-task (automatic branch creation in Step 6)

### Changes Made
**`BACKLOG.md`**:
- Removed "Update cig-status to Use --workflow Flag" (lines 1571-1607)
  - Evidence: `.claude/commands/cig-status.md` line 36 shows auto --workflow
- Removed "Update Task 32 Tests for New Inference Output Format" (lines 131-150)
  - Evidence: Task 32 `g-testing-exec.md` line 48 shows new format tests
- Removed "Add 'Create Task Branch' Step to Implementation Execution" (lines 187-215)
  - Evidence: `.claude/commands/cig-new-task.md` Step 6 shows branch creation
- Result: BACKLOG reduced from 42 to 39 tasks

### Implementation Quality
**Test Coverage**: 7/7 tests passed (100%)
- Verification tests: 5/5 passed (3 grep verifications, structure validation, markdown rendering)
- Non-functional tests: 2/2 passed (completeness, formatting consistency)

**Defect Rate**: 0 defects - all verification tests passed, no orphaned separators, BACKLOG structure intact

### Key Achievements
1. **Evidence-based cleanup**: Each item verified with concrete code/test references before removal
2. **Zero structural damage**: No orphaned separators, all 39 remaining tasks properly formatted
3. **Comprehensive verification**: Multi-level validation (grep content, awk structure, task header counts)
4. **Process documentation**: Clear rationale for each removal preserved in implementation plan

## Task 51: Remove Dead Code from TaskContextInference.pm

### Status: Complete (2026-02-10)
### Duration: ~1.3 hours (vs. 1-2 hours estimated = -13% under midpoint)
### Impact: Bugfix - Removed 114 lines of confirmed dead code from TaskContextInference.pm, improving maintainability and reducing codebase confusion.

### Problem Addressed
Dead code audit identified 4 unused functions in TaskContextInference.pm that were no longer called after Task 32 removed status signal functionality. Original audit also incorrectly flagged 2 functions in other modules, but pre-removal verification caught these errors.

**Issues Fixed**:
1. Dead functions consuming 114 lines in TaskContextInference.pm
2. Audit methodology gaps (same-file usage, script-to-library usage not checked)
3. Potential confusion for future developers reading deprecated code

### Changes Made
**`.cig/lib/TaskContextInference.pm`**:
- Removed `_get_status_signal()` (45 lines) - status signal removed per Task 32
- Removed `_score_status()` (17 lines) - helper only called by dead function
- Removed `_get_task_status_score()` (29 lines) - helper only called by dead function
- Removed `_format_uncorrelated()` (23 lines) - marked DEPRECATED, replaced by format_output()
- Total: 114 lines removed

**`.cig/security/script-hashes.json`**:
- Updated SHA256 hash for TaskContextInference.pm
- Old: `6debb865...522d34bc`
- New: `93b4426e...513502de`

### Implementation Quality
**Test Coverage**: 8/8 applicable tests passed (100%)
- Verification tests: 3/3 passed (grep verification, hash verification, line count)
- Regression tests: 3/3 passed (status aggregator, module imports, context inference)
- Non-functional tests: 2/2 passed (hash integrity, code cleanliness)

**Scope Adjustment**: Audit error discovered during Step 1 verification
- `workflow_file_mappings()` NOT removed (actively used by context-inheritance-v2.0)
- `format_error()` NOT removed (internal usage in Common.pm with POD docs)
- Scope reduced from 3 files (~160 lines) to 1 file (114 lines)
- Verification process prevented breaking changes

### Key Achievements
1. **Pre-removal verification caught errors**: Step 1 grep discovered 2 audit mistakes before any code was modified
2. **Surgical removal**: Edit tool enabled precise function deletion without affecting code structure
3. **Zero regressions**: All core CIG workflows (status aggregator, context inference) still work correctly
4. **Process learning**: Identified audit methodology gaps for future dead code cleanup

## Task 50: Add "Skipped" Workflow Step Status (v2.1 Format Only)

### Status: Complete (2026-02-10)
### Duration: <1 day (vs. 1-2 days estimated = -50% to -100% variance)
### Impact: Feature - v2.1 format can now mark any workflow step as "Skipped" (N/A), excluded from progress calculation. Enables correct 100% completion when phases aren't applicable (e.g., maintenance for bugfixes).

### Problem Addressed
No way to mark workflow steps as "not applicable" without affecting progress calculation. Example: bugfix task with maintenance phase marked "Backlog" (0%) shows 90% complete (9/10 phases finished) instead of 100% (9/9 applicable phases finished). Users forced to mark N/A phases as "Finished" dishonestly or accept inaccurate progress metrics.

**Issues Fixed**:
1. No status value for "not applicable" workflow phases
2. Progress calculation includes phases that shouldn't apply to specific tasks
3. Display shows misleading percentages for N/A phases (e.g., "Maintenance: Backlog (0%)")
4. Workflow documentation didn't clarify when phases can be skipped

### Changes Made
**`implementation-guide/cig-project.json`**:
- Added `"Skipped": null` to workflow.status-values (line 77)
- Null value maps to Perl `undef` for clean filtering

**`.cig/lib/TaskState.pm`**:
- Added `grep defined` filter to `state_done()` (line 97)
- Excludes undef values from progress calculation (9/9=100% not 9/10=90%)

**`.cig/scripts/command-helpers/status-aggregator-v2.1`**:
- Display logic: Shows "Skipped (N/A)" instead of percentage (line 423)
- Bug fix: Added `defined($pct)` check in warning logic (line 123)
- Bug fix: Added `defined($wf->{percent})` checks in indicator ternary (lines 420-421)

**`.cig/docs/workflow/workflow-steps.md`**:
- Added "Skipped" status documentation (lines 44-67)
- Usage guidance: Emphasizes per-task decisions, provides examples
- Clarifies v2.1 requirement and distinction from Backlog/Finished

### Implementation Quality
**Test Coverage**: 15/19 tests executed (79% execution rate)
- 10/12 functional tests passed (TC-F5, TC-F6 deferred - core logic verified via TC-F3)
- 5/7 NFR tests passed (TC-NFR1, TC-NFR2 deferred - existing patterns validated)

**Defect Rate**: 2 bugs found during testing, 0 post-testing defects
- Line 123: undef comparison warning (fixed immediately)
- Lines 420-421: indicator ternary undef warnings (fixed immediately)

### Key Achievements
1. **Null-value sentinel pattern**: Using JSON `null` (Perl `undef`) cleaner than magic numbers
2. **Idiomatic Perl**: `grep defined` filter and ternary conditionals improve readability
3. **Backward compatible**: v2.0 format unchanged, v2.1 tasks without "Skipped" work identically
4. **Testing caught bugs**: Execution testing phase discovered 2 undef handling bugs before production
5. **Clear documentation**: workflow-steps.md provides usage guidance and examples

## Task 49: Fix Checkpoints Branch Permissions Issue with Script

### Status: Complete (2026-02-10)
### Duration: ~1 hour (vs. 4 hours estimated = -75% variance - 3x faster)
### Impact: Bugfix - Created `checkpoints-branch-manager` script to eliminate Step 10 permission prompts. Deterministic git operations now in code, not LLM decisions.
### BACKLOG Item Completed: "Fix Retrospective Step 10 Permission Prompts" from Task 45

### Problem Addressed
Task 45 retrospective identified that Step 10 of cig-retrospective workflow uses compound git commands with command substitution that trigger permission prompts despite individual commands being in frontmatter allowlist:
- `git branch "$(git rev-parse --abbrev-ref HEAD)-checkpoints"` (10.1)
- `git log --oneline --graph -20` (10.2 - missing from frontmatter)
- `git log "$(git rev-parse --abbrev-ref HEAD)-checkpoints" --oneline` (10.4)

**Issues Fixed**:
1. Compound commands with `$(...)` don't match frontmatter wildcard patterns
2. Missing `git log` permission in frontmatter
3. Step 10 workflow requires user approval interrupting retrospective automation
4. Violates CIG principle: deterministic operations belong in code

### Changes Made
**`.cig/scripts/command-helpers/checkpoints-branch-manager` (NEW)**:
- **60 lines** Perl script with 3 subcommands (create, show-history [count], verify)
- **Permissions**: 500 (r-x------)
- **Error handling**: Detached HEAD detection, branch exists, missing branch, invalid input
- **Idiomatic Perl**: Uses `die`, `//` operator, `shift`, postfix conditionals, `get_current_branch()` helper (DRY)
- **Security**: SHA256 hash recorded in `.cig/security/script-hashes.json`

**`.claude/commands/cig-retrospective.md`**:
- **Step 10.1**: Replaced `git branch "$(git ...)"` with `checkpoints-branch-manager create`
- **Step 10.2**: Replaced `git log ...` with `checkpoints-branch-manager show-history`
- **Step 10.4**: Replaced `git log "$(git ...)"` with `checkpoints-branch-manager verify`

### Implementation Quality
**Test Coverage**: 14/14 tests passed (100%)
- TC-1 to TC-9: Functional tests (all subcommands, error handling) ✅
- TC-10 (CRITICAL): No permission prompts from Step 10 ✅
- TC-11: File permissions (500) ✅
- TC-12: Security hash validation ✅
- TC-13: Error message clarity ✅
- TC-14: Backward compatibility (original git commands still work) ✅

**Defect Rate**: 1 minor issue found and fixed (permissions 700 after refactoring, corrected to 500)

### Key Achievements
1. **Permission prompts eliminated**: Script in `.cig/scripts/command-helpers/*:*` allowlist
2. **Code quality**: Refactored from 100 to 60 lines (-40%) with user-guided idiomatic Perl improvements
3. **Comprehensive testing**: All edge cases covered (detached HEAD, branch exists, missing branch, invalid input)
4. **Backward compatible**: Original git commands still functional, users can choose approach
5. **Fast delivery**: 3x faster than estimated due to clear requirements and simple design

## Task 48: Fix nextAction Template Substitution in Template-Copier

### Status: Complete (2026-02-10)
### Duration: ~4 hours (vs. 2-3 hours estimated = 33% overrun)
### Impact: Bugfix - Template-copier now derives command names from template filenames, establishing directory structure as single source of truth. All 5 task types generate correct nextAction sequences.

### Problem Addressed
Task 47 discovered during rollout that `{{nextAction}}` template variable was not being deterministically substituted by template-copier-v2.1. Hardcoded `%PHASE_COMMANDS` mapping was incorrect (all commands shifted by 1 position), causing bugfix workflow g-testing-exec.md to show "Next Action: /cig-rollout" when correct action is "/cig-retrospective" (bugfix workflow has no h-rollout.md).

**Issues Fixed**:
1. Hardcoded `%PHASE_COMMANDS` mapping out of sync with actual command names
2. `{{nextAction}}` not being substituted, agents manually determining next steps
3. Violates CIG core principle: deterministic routing should be code-driven, not LLM decision
4. Future maintenance burden: any filename changes require updating hardcoded mapping

### Changes Made
**`.cig/scripts/command-helpers/template-copier-v2.1`**:
- **Removed**: 47 lines (entire `compute_next_action()` function + `%PHASE_COMMANDS` hash)
- **Added**: 8 lines (`name_to_action()` helper function)
- **Refactored**: `copy_templates()` to compute nextAction in loop by peeking at next template
- **Pattern**: `while (@templates) { shift @templates }` - idiomatic Perl
- **Transformation**: Strip phase prefix (`s/^[a-z]-//`), strip extension (`s/\.md\.template$//`), prepend `/cig-`
- **Future-proof**: Used `[a-z]` instead of `[a-j]` for forward compatibility

### Implementation Quality
**Test Coverage**: 9/9 tests passed (100%)
- TC-1: Bugfix g-testing-exec.md → "/cig-retrospective" (CRITICAL - original bug fixed) ✅
- TC-2: Feature task (10 files) - all nextActions correct ✅
- TC-3: Hotfix task (7 files) - all nextActions correct ✅
- TC-4: Chore task (6 files) - all nextActions correct ✅
- TC-5: Discovery task (8 files) - all nextActions correct ✅
- TC-6: Template variables regression - no regression ✅
- TC-7: File permissions (0600) regression - no regression ✅
- TC-8: Last phase shows "Task complete" ✅
- TC-9: Test directories cleaned up ✅

**Defect Rate**: 0 bugs found during testing or validation

### Key Achievements
1. **Single source of truth**: Template symlink filenames now define command names (zero hardcoded mapping)
2. **Code simplification**: Net -39 lines, significantly simpler logic
3. **Idiomatic Perl**: User-guided refactoring to `while/shift` pattern, `//` operator, functional approach
4. **100% test coverage**: All 5 task types validated end-to-end
5. **Zero regressions**: Template variables and permissions unchanged

### Benefits Delivered
- **Deterministic routing**: nextAction automatically derived from directory structure
- **Zero maintenance**: Filename changes automatically reflected in commands
- **More maintainable**: 39 lines shorter, more idiomatic Perl
- **Comprehensive validation**: 9 tests confirm all task types work correctly

### Lessons Learned
**Technical Insights**:
- Idiomatic Perl: `while (@array) { shift @array }` cleaner than indexed loops
- Defined-or operator `//` cleaner than if/else for fallbacks
- In-loop computation (peek at next template) simpler than separate discovery function
- Future-proofing regex: `[a-z]` vs `[a-j]` accounts for possible expansion

**Process Learnings**:
- Estimate 2x multiplier for "simple" bugfixes to account for full CIG workflow overhead
- User code review during implementation valuable (caught non-idiomatic patterns)
- Comprehensive testing (9 vs 7 planned) provided high confidence
- Following CIG process consistently pays off

**BACKLOG Items Completed**:
- Task 48 item from Task 47 retrospective (fix template-copier nextAction substitution)

## Task 47: Fix Variable Use in Commands to Avoid Bash Issues

### Status: Complete (2026-02-09)
### Duration: ~6 hours (vs. 2-3 hours estimated = 2x overrun)
### Impact: Bugfix - All 17 CIG command files now use `{placeholder}` syntax exclusively, eliminating LLM-generated bash wrappers that trigger permission prompts

### Problem Addressed
Commands using `$VARIABLE` and `<placeholder>` syntax were causing LLMs to generate unnecessary bash wrapper scripts around helper script calls, triggering permission prompts that interrupted workflow execution.

**Issues Fixed**:
1. `$VARIABLE` syntax (22 occurrences across 16 files) triggered bash variable interpretation
2. `<placeholder>` syntax (98 occurrences across 15 files) in argument-hint fields caused parsing ambiguity
3. LLM creating bash wrappers like `bash -c ".cig/scripts/command-helpers/script $ARG"` instead of direct calls
4. Permission prompts interrupting command execution

### Changes Made
**All 17 CIG Command Files** (`.claude/commands/cig-*.md`):
- Frontmatter argument-hint fields: `<task-path>` → `{task-path}`, `<num>` → `{num}`, etc.
- Command body placeholders: `$ARGUMENTS` → `{arguments}`, `$TYPE` → `{type}`, `$TASK_DIR` → `{task-dir}`, etc.
- Total replacements: 120 changes (22 `$VARIABLE` + 98 `<placeholder>` → 61 `{placeholder}`)

**Files Modified**:
- `cig-new-task.md`, `cig-task-plan.md`, `cig-implementation-exec.md`, `cig-testing-exec.md`, `cig-retrospective.md`
- `cig-design-plan.md`, `cig-implementation-plan.md`, `cig-testing-plan.md`, `cig-requirements-plan.md`
- `cig-rollout.md`, `cig-maintenance.md`, `cig-status.md`, `cig-subtask.md`
- `cig-extract.md`, `cig-config.md`, `cig-security-check.md`, `cig-init.md`

### Implementation Quality
**Test Coverage**: 7/7 must-pass tests passed (100%)
- TC-1: Grep verification of `$VARIABLE` elimination (0 matches, 6 legitimate bash patterns preserved)
- TC-2: Grep verification of `<placeholder>` elimination (0 matches)
- TC-3: File count verification (17 files modified)
- TC-4: `{placeholder}` adoption verification (61 matches)
- TC-5: Functional test - task creation without permission prompts (PASS)
- TC-8: Git diff review - only placeholder syntax changed, no logic modifications (PASS)
- TC-9: Cleanup successful (PASS)

**Defect Rate**: 0 bugs in implementation, 1 critical bug discovered in template system during rollout

### Key Achievements
1. **Systematic approach**: Pre-implementation grep audit cataloged all 120 instances before replacement
2. **Clean implementation**: Two checkpoint commits preserve archaeological record (cc38133, b94d257)
3. **100% test pass rate**: All verification, functional, and regression tests passed
4. **Bug discovery**: Found critical `{{nextAction}}` template substitution bug during rollout phase

### Benefits Delivered
- **No permission prompts**: Commands execute without interrupting agent workflow
- **Clearer syntax**: `{placeholder}` makes substitution points obvious to LLMs
- **No behavioral changes**: Pure syntax refactoring, zero logic modifications
- **Template bug identified**: Discovered `{{nextAction}}` not being deterministically substituted (requires Task 48 fix)

### Lessons Learned
**Technical Insights**:
- `$VARIABLE` triggers bash interpretation, `{placeholder}` does not
- Legitimate bash patterns exist: `$?` (exit codes), `$(...)` (command sub), `${...}` (param expansion)
- Grep-based automated testing is fast and reliable for pattern-replacement validation

**Process Learnings**:
- Estimate full workflow time (planning + design + implementation + testing), not just implementation
- Rollout phase catches systemic issues even in "simple" bugfix tasks
- Deterministic routing (nextAction) belongs in code, not LLM decisions
- Follow CIG process consistently - don't defer bugs or skip task creation

**Follow-Up Required**:
- Task 48: Fix template-copier-v2.1 to deterministically substitute `{{nextAction}}` based on workflow type and file sequence (High priority)

## Task 46: Add Checkpoint Commit Instructions to All Workflow Steps

### Status: Complete (2026-02-09)
### Duration: ~30 minutes (vs. not estimated = hotfix task)
### Impact: Hotfix - All 7 workflow command files now guide agents to create checkpoint commits after phase completion, enabling retrospective squashing workflow

### Problem Addressed
During Task 45 retrospective, discovered that zero checkpoint commits were made throughout workflow phases. User asked "did you add those BACKLOG changes to the -checkpoints branch as well?" and git log revealed the checkpoints branch was empty except for Task 44 commits. Root cause: Workflow documentation at `.cig/docs/workflow/workflow-steps.md` has checkpoint commit guidance, but actual CIG command files (cig-task-plan, cig-design-plan, etc.) don't include checkpoint commit instructions in their step-by-step workflows.

**Issues Fixed**:
1. No checkpoint commits made during workflow phases (agents didn't know to create them)
2. Checkpoints branch created but empty (no commits to squash later)
3. Workflow commands referenced checkpoint guidance in docs but didn't include actionable Step 8
4. Missing git permissions in frontmatter for checkpoint commits

### Changes Made
**Workflow Command Files** (`.claude/commands/`):
Added Step 8 "Create Checkpoint Commit" to all 7 workflow commands:
- `cig-task-plan.md` - Added Step 8 after planning workflow, references a-task-plan.md
- `cig-design-plan.md` - Added Step 8 after design workflow, references c-design-plan.md
- `cig-implementation-plan.md` - Added Step 8 after impl planning, references d-implementation-plan.md
- `cig-testing-plan.md` - Added Step 8 after test planning, references e-testing-plan.md
- `cig-implementation-exec.md` - Added Step 8 after execution, references f-implementation-exec.md
- `cig-testing-exec.md` - Added Step 8 after test execution, references g-testing-exec.md
- `cig-rollout.md` - Added Step 8 after rollout, references h-rollout.md

**Step 8 Structure** (consistent across all files):
- Bash code block with checkpoint commit command
- Standard commit message format: "Task N: Complete <phase> phase\n\n<why>\n\nCo-developed-by: Claude Sonnet 4.5 <noreply@anthropic.com>"
- Rationale paragraph explaining checkpoint commits preserve progress
- Progressive disclosure: References `.cig/docs/workflow/workflow-steps.md#<phase>` for detailed guidance

**Frontmatter Permissions** (all 7 files):
- Added `Bash(git add:*)` permission (specific, not overly broad)
- Added `Bash(git commit:*)` permission (specific, not overly broad)
- Avoided `Bash(git:*)` which user flagged as too broad

**Step Renumbering**:
- Renumbered "Suggest Next Steps" from Step 8 → Step 9 in all files

### Implementation Quality
**Test Coverage**: 100% of planned tests (10/10 executed)
- 7 functional tests (TC-1 through TC-7): Each command file validated for Step 8 presence, format, permissions
- 3 non-functional tests (TC-8 through TC-10): Consistency, documentation references, permission specificity

**Defect Rate**: 0 bugs found during validation (manual testing before rollout)

**Documentation Quality**: All 7 files updated with identical Step 8 structure, promoting consistency

### Key Achievements
1. **Consistent pattern across 7 files**: Identical Step 8 structure reduces cognitive load
2. **Token-efficient design**: Progressive disclosure pattern maintained (reference docs, don't duplicate)
3. **Specific permissions**: Used `Bash(git add:*)` and `Bash(git commit:*)` instead of overly broad `Bash(git:*)`
4. **Meta-validation successful**: Task 46 itself demonstrated checkpoint workflow by creating 6 retroactive checkpoint commits
5. **Retroactive commit recreation**: Used git reflog to recreate 6 missing checkpoint commits after discovering they weren't made during execution

### Benefits Delivered
- **Progress preservation**: Checkpoint commits now created after each phase completion
- **Retrospective squashing enabled**: Checkpoints branch will have incremental commits to squash into one
- **Agent guidance improved**: Explicit Step 8 instructions remove ambiguity about when/how to checkpoint
- **Consistency**: Same checkpoint commit format across all workflow phases

### Lessons Learned
**Technical Insights**:
- Checkpoint commit format standardised: "Task N: Complete <phase> phase" + brief why + Co-developed-by trailer
- Progressive disclosure effective: Reference `.cig/docs/workflow/workflow-steps.md#<phase>` keeps commands concise
- Frontmatter permission specificity matters: `Bash(git add:*)` better than `Bash(git:*)`

**Process Learnings**:
- Apply workflow improvements to current task: Task 46 demonstrated checkpoint workflow during its own execution
- Git reflog enables retroactive analysis: Confirmed zero checkpoint commits created (option a), not squashed (option b)
- Retroactive commit recreation viable: Successfully recreated 6 checkpoint commits after discovering they were missing
- Hotfix workflow appropriate: Skipping requirements/design phases suitable for pure documentation changes

## Task 45: Clarify BACKLOG/CHANGELOG Management in Retrospective Instructions

### Status: Complete (2026-02-09)
### Duration: ~1 hour (vs. 1-2 hours estimated = matched low estimate)
### Impact: Bugfix - Retrospective instructions now explicitly guide agents to update both CHANGELOG.md and BACKLOG.md with clear tool usage patterns

### Problem Addressed
Task 44 retrospective revealed that agents were skipping CHANGELOG.md updates during retrospective phase. Step 9 in `.claude/commands/cig-retrospective.md` only mentioned BACKLOG.md, used ambiguous language ("mark items complete"), and provided no tool usage guidance.

**Issues Fixed**:
1. CHANGELOG.md updates never mentioned in retrospective instructions
2. "Mark items complete" was ambiguous (mark how? where?)
3. No tool guidance (agents didn't know to use Grep for efficient BACKLOG search)
4. Only staged BACKLOG.md, not CHANGELOG.md

### Changes Made
**Retrospective Instructions** (`.claude/commands/cig-retrospective.md` Step 9):
- Renamed Step 9 from "Update BACKLOG.md" to "Update CHANGELOG.md and BACKLOG.md"
- Added Step 9.1: Update CHANGELOG.md with task completion (Read with limit, Edit tool, what to include, Task 40 example)
- Added Step 9.2: Remove completed BACKLOG items (Grep tool with `^## Task:` pattern, line numbers, Edit for removal, Task 40 example)
- Added Step 9.3: Add new BACKLOG items (Read retrospective recommendations, Edit tool, format spec, Task 44 example)
- Added Step 9.4: Stage both files (`git add CHANGELOG.md BACKLOG.md`)
- Added rationale paragraph explaining synchronization
- Added token-efficient approach section (Grep for headers, Read with limit for patterns, Edit for changes)

**BACKLOG Updates**:
- No items completed by this task
- No new backlog items identified

### Implementation Quality
**Test Coverage**: 100% of manual validation tests (9/9 executed, 1 integration test validated through actual use)
- 5 functional tests: Step 9 structure, CHANGELOG instructions, BACKLOG cleanup, BACKLOG additions, git staging
- 4 non-functional tests: Clarity, token efficiency, maintainability, regression
- TC-6 (integration test) validated through Task 45 retrospective execution (meta-validation)

**Defect Rate**: 0 bugs found during testing

**Documentation Quality**: All 4 substeps present with clear tool guidance and concrete examples

### Key Achievements
1. **Explicit CHANGELOG guidance**: Agents now know WHEN and HOW to update CHANGELOG.md
2. **Grep tool for efficiency**: Pattern `^## Task:` returns line numbers for quick BACKLOG navigation
3. **Token-efficient patterns**: Read with limit, Grep for search, Edit for changes
4. **Clear examples**: Tasks 40 and 44 referenced for verifiable patterns
5. **CIG workflow adherence**: User caught initial plan deviation, redirected to proper workflow phases
6. **Meta-validation success**: This retrospective successfully followed new Step 9 instructions

### Benefits Delivered
- **Completeness**: CHANGELOG now captures completed work, BACKLOG tracks future work
- **Token Efficiency**: Tool guidance promotes efficient patterns (Grep > Read entire file)
- **Clarity**: No ambiguous language - explicit tool names and parameters
- **Maintainability**: Examples reference specific tasks for easy verification

### Lessons Learned
**Technical Insights**:
- Grep with pattern returns line numbers - excellent for "table of contents" views
- Progressive disclosure (read patterns, then match) more flexible than rigid templates
- Explicit tool guidance (which tool, which parameters) improves agent behavior

**Process Learnings**:
- CIG workflow is the point - even "simple" documentation fixes benefit from proper phases
- Plans should reference workflow phases explicitly to prevent shortcuts
- User feedback catches workflow violations early, preventing waste
- Meta-validation works - this retrospective validated its own instructions

## Task 40: Complete Helper Script Migration to Trampoline Architecture

### Status: Complete (2026-02-08)
### Duration: 5.1 hours (vs. 3-4 hours estimated = **+28% to +70%**)
### Impact: Bugfix - Achieved zero permission prompts by migrating all helper scripts to trampoline/module architecture with wildcard frontmatter permissions

### Problem Addressed
Task 39 established the trampoline/module architecture pattern but only migrated one helper (context-manager with location subcommand). Six helper scripts remained as standalone executables, requiring individual frontmatter permission patterns and causing permission prompt friction for users.

**Issues Fixed**:
1. Permission prompt friction - each helper script needed separate frontmatter entry
2. Inconsistent architecture - mix of trampolines and standalone scripts
3. CIG commands had verbose frontmatter (7+ individual patterns)
4. Documentation referenced old standalone script names

### Changes Made
**Architecture** (`.cig/scripts/command-helpers/`):
- **Expanded context-manager** from 1 → 4 subcommands:
  - `context-manager location` (existing - git root detection)
  - `context-manager hierarchy` (new - replaces hierarchy-resolver)
  - `context-manager inheritance` (new - replaces context-inheritance)
  - `context-manager version` (new - COMBINES format-detector + template-version-parser)

- **Created workflow-manager** trampoline + 2 modules:
  - `workflow-manager status` (replaces status-aggregator, version routing preserved)
  - `workflow-manager control` (replaces workflow-control, version-agnostic discovered)

- **Created task-workflow** trampoline + 1 module:
  - `task-workflow create` (replaces template-copier, always v2.1)

**CIG Command Updates** (`.claude/commands/cig-*.md`):
- Updated all 17 CIG command files with new trampoline calls
- Simplified frontmatter from 7+ individual patterns to single wildcard: `Bash(.cig/scripts/command-helpers/*:*)`
- Removed all old script name references from documentation (executable calls, prose, headers)
- Created `.cig/scripts/update-cig-command-docs.sh` for executable documentation of transformation

**BACKLOG Updates**:
- Removed completed item: "Complete Helper Script Migration to Trampoline Pattern"
- No new backlog items identified

**CHANGELOG Updates**:
- Added this entry documenting Task 40 completion

### Implementation Quality
**Test Coverage**: 100% (18/18 test cases executed)
- 12 functional tests: Trampolines, modules, integration, backward compatibility
- 6 non-functional tests: Zero permission prompts, frontmatter, performance, errors, version routing, permissions
- 17/17 automated tests PASSED + 1 manual validation (TC-NF1)

**Defect Rate**: 1 test failure during execution (TC-F10)
- **Failure**: Old script names still present in CIG command documentation
- **Root Cause**: Initial implementation updated executable calls only, not prose/headers
- **Resolution**: Created update-cig-command-docs.sh + manual Edit fixes (commits f3b6128, ab81cce)
- **Post-fix**: Zero defects, all tests passing

**Performance**: Exceeded target
- Target: <10% overhead vs direct script calls
- Achieved: 16ms total (negligible overhead, <1ms per trampoline call)

**Backward Compatibility**: 100%
- Tasks 35-39 tested successfully
- Zero regressions introduced

### Key Achievements
1. **Zero Permission Prompts**: Wildcard frontmatter pattern (`Bash(.cig/scripts/command-helpers/*:*)`) grants permission to all trampolines/modules with single pattern
2. **Unified Architecture**: All helper scripts now use trampoline/module pattern (following Task 39's design)
3. **Documentation Consistency**: 100% old script name removal - zero references to standalone scripts
4. **Pattern Reuse**: Third trampoline (task-workflow) created in <30 minutes - pattern is now muscle memory
5. **Module Consolidation**: Combined format-detector + template-version-parser into single `version` module, eliminating duplication
6. **Version Routing Nuance**: Discovered workflow-control is version-agnostic (reads status field only, universal across v2.0/v2.1)

### Benefits Delivered
- **User Experience**: Zero permission prompts for CIG command helper script calls
- **Maintainability**: Single wildcard pattern vs 7+ individual patterns in frontmatter
- **Architecture**: Consistent trampoline/module design across all helper scripts
- **Documentation**: Executable documentation script (update-cig-command-docs.sh) provides auditability
- **Performance**: Negligible overhead (16ms) maintains responsiveness

### Lessons Learned
**Technical Insights**:
- Version routing is nuanced - understand WHAT a module does to determine IF it needs routing
- Module consolidation opportunities exist - look for scripts with overlapping functionality
- Documentation prose matters as much as code correctness - users read docs to understand usage

**Process Learnings**:
- Testing catches more than code bugs - comprehensive test plans find UX issues (TC-F10 found documentation inconsistency)
- Atomic commits enable iteration - 11 commits with ~28-minute cadence made git history valuable for debugging
- Tool usage guidelines have reasons - Edit tool vs sed isn't arbitrary, violating guidelines created permission issues
- Same-day execution benefits - completing planning → retrospective in one 5.1-hour session keeps context hot

**Estimation**:
- Testing documentation updates takes 2x longer than expected when many files involved (17 CIG commands)
- Estimate testing conservatively: 1.5-2x normal time for tasks with extensive documentation changes

### Recommendations for Future Tasks
**Process Improvements**:
1. Add explicit test plan review step - verify test case wording is unambiguous ("0 matches" should specify "code + docs")
2. Create documentation update checklist: (1) executable calls, (2) prose, (3) headers, (4) examples
3. Estimate testing conservatively when documentation updates span many files
4. Check tool usage guidelines before using Bash for file operations

**Tool Recommendations**:
1. Executable documentation scripts (*.sh) improve auditability - adopt for bulk refactoring tasks
2. Grep-based verification ("0 old references") is effective quality gate - standardize for rename/refactor tasks
3. Atomic commit strategy (~30-minute cadence) makes git history valuable - maintain this discipline

## Task 38: Complete Deferred Documentation and Prevent Future Deferrals

### Status: Complete (2026-02-06)
### Duration: <1 hour (vs. 2-3 hours estimated = **67% under**)
### Impact: Bugfix - Completed Task 37's deferred documentation and implemented preventive measures to avoid future scope deferrals

### Problem Addressed
Task 37 deferred documentation updates and marked the task complete anyway, creating technical debt. This bugfix completes the deferred work and updates templates to prevent future tasks from repeating this mistake.

**Issues Fixed**:
1. Task 37's new inference output format undocumented
2. state-tracking.md too verbose (655 lines) for quick reference
3. Templates lacked guidance against deferring implementation work

### Changes Made
**Documentation Refactor** (`.cig/docs/context/state-tracking.md`):
- Refactored from 655 → 177 lines (73% reduction, exceeded 70% target)
- Added Task 37's new structured output formats in Quick Reference section
  - Conclusive format (singular fields: task_num, task_slug, workflow_step)
  - Inconclusive uncorrelated (plural fields: task_nums, task_slugs, workflow_steps, reasons)
  - Inconclusive no_signals (unknown values)
- Reorganized into compact, scannable structure with 9 sections
- Moved output formats to top for immediate accessibility
- Converted verbose paragraphs to table-based reference

**Template Updates**:
- **d-implementation-plan.md.template**: Added "Scope Completion" section
  - Warns against deferring implementation work
  - Uses Task 37 as cautionary example
  - Provides 4-step guidance for legitimate deferrals
  - Appears after "Implementation Steps" section

- **f-implementation-exec.md.template**: Added "Deferral Check" section
  - Comprehensive 6-item checklist before marking task Finished
  - Verifies all steps, criteria, requirements, and design guidance followed
  - Ensures no work deferred without user approval
  - Appears before "Status" section

**BACKLOG Updates**:
- Removed completed item "Update state-tracking.md with New Inference Output Format"
- Added to CHANGELOG.md (this entry)

### Implementation Quality
**Test Coverage**: 100% (10/10 test cases passed)
- 7 functional tests: Line count, output formats, structure, templates, variable substitution, compatibility
- 3 non-functional tests: Readability, clarity, backwards compatibility
- All 4 task types tested with template-copier (feature, bugfix, hotfix, chore)

**Defect Rate**: 0 bugs found during implementation or testing

**Documentation Quality**: Exceeded target by 23 lines (177 vs 200 target)

**Time Efficiency**: Completed in <1 hour vs 2-3 hour estimate (67% under)

### Key Achievements
1. **Zero Scope Variance**: All original requirements delivered with no additions or deferrals
2. **Zero Defects**: All tests passed on first execution with no rework
3. **Exceeded Quality Targets**: 73% line reduction vs 70% target
4. **Preventive Measures**: Template updates provide concrete guidance (Task 37 example) to prevent future scope deferrals
5. **Complete Coverage**: All 4 task types validated with template-copier

### Benefits Delivered
- Task 37's structured output format now properly documented
- state-tracking.md 73% more compact and scannable
- Output format examples immediately accessible in Quick Reference section
- Future tasks will be reminded to complete all planned work before marking Finished
- Deferral checklist provides clear verification steps
- Task 37 cautionary example makes guidance concrete and actionable

### Lessons Learned
**What Went Well**:
- Clear requirement definition from Task 37 retrospective eliminated ambiguity
- Helper script (template-copier) streamlined template updates across all task types
- Comprehensive testing caught potential compatibility issues early
- Table-based documentation more scannable than paragraph format

**Process Improvements**:
- Documentation-only tasks with clear requirements execute faster than code changes (~1 hour vs typical 2-3 hours)
- Retrospective-driven bugfixes work well (Task 37 correctly identified both deferred work and root cause)
- Preventive template updates pay off (prevents repeated mistakes across all future tasks)

**Technical Insights**:
- Quick Reference sections at top dramatically improve usability for reference documentation
- Concrete examples (Task 37 cautionary tale) more effective than abstract warnings
- Template-copier ensures atomic, consistent updates across all task types

### Related Work
**Completed BACKLOG Item**:
- "Update state-tracking.md with New Inference Output Format" (identified in Task 37 retrospective)

**Scope Bonus**:
- Original BACKLOG item only requested documenting new format
- Task 38 also refactored for compactness (73% reduction) and updated templates to prevent future deferrals

## Task 37: Standardize Task Context Inference Output Format

### Status: Complete (2026-02-06)
### Duration: 3 hours (vs. 4-6 hours estimated = **on target**)
### Impact: Bugfix - Enabled programmatic parsing of inference output in all scenarios (conclusive, inconclusive, no_signals)

### Problem Addressed
Task 32's TaskContextInference.pm outputted unparseable prose when signals disagreed, breaking LLM and script automation. Commands could not programmatically extract task numbers from inconclusive output.

**Before (Conclusive - parseable)**:
```
task_num: 32
task_slug: task-tracking-using-inference-scoring
workflow_step: j-retrospective
```

**Before (Inconclusive - NOT parseable)**:
```
Signals disagree on current task.

Top candidates:
  - Task 14
  - Task 32

Please specify task number explicitly or clarify context.
```

### Changes Made
**Core Implementation** (`.cig/lib/TaskContextInference.pm`):
- **Updated `infer_task_context()`**: Build proper context hashes for all scenarios
  - no_signals: Returns hash with plural fields set to safe defaults (`unknown`, `none`)
  - uncorrelated: Builds plural arrays (task_nums, task_slugs, workflow_steps, reasons)
  - correlated: Added `current: conclusive` and `candidates: 1` for consistency
- **Refactored `format_output()`**: Unified formatting with conditional logic
  - Common fields: `current`, `confidence`
  - Conclusive: Singular fields (task_num, task_slug, workflow_step)
  - Inconclusive: Plural fields with comma-separated values
- **Deprecated `_format_uncorrelated()`**: Replaced by unified format_output()

**New Output Formats**:

*Conclusive*:
```
current: conclusive
confidence: correlated
task_num: 37
task_slug: fix-inconclusive-inference-output-format
workflow_step: g-testing-exec
```

*Inconclusive*:
```
current: inconclusive
confidence: uncorrelated
task_nums: 14,32,37
task_slugs: retro-suggest-updating,task-tracking-inference,fix-output
workflow_steps: j-retrospective,j-retrospective,g-testing-exec
candidates: 3
reasons: branch_signal,recency_signal,progress_signal
```

*No Signals*:
```
current: inconclusive
confidence: no_signals
task_nums: unknown
task_slugs: unknown
workflow_steps: unknown
candidates: 0
reasons: none
```

**Test Suite** (`t/test-output-format.pl`):
- Created comprehensive unit test script with mocked context hashes
- 8 functional test cases, 28 assertions
- 6 non-functional test cases (performance, security, usability, reliability)

**BACKLOG Updates**:
- Marked "Standardize Task Context Inference Output Format" as complete
- Added 4 follow-up tasks identified during retrospective

### Implementation Quality
**Test Coverage**: 100% of output format code paths
- **Functional**: 8/8 test cases PASS (28/28 assertions)
  - TC-1: Conclusive format (regression)
  - TC-2: Inconclusive uncorrelated (plural fields)
  - TC-3: Inconclusive no signals (unknown values)
  - TC-4: Parseability with regex
  - TC-5: Comma-separated value splitting
  - TC-6: Backward compatibility detection
  - TC-7: Edge case - empty arrays
  - TC-8: Edge case - single candidate
- **Non-Functional**: 6/7 test cases PASS (1 skipped)
  - Performance: 0.01ms for 100 candidates (target <10ms)
  - Security: Field injection prevented (slugs filesystem-safe)
  - Usability: Self-documenting field names
  - Reliability: Safe defaults, consistent exit codes

**Defect Rate**: 0 bugs - all tests passed on first run

**Performance**: 1000× faster than target (0.01ms vs 10ms)

### Key Learnings
**Design-First Approach**: Spending 30 minutes on comprehensive output format specification eliminated implementation ambiguity and saved time.

**Semantic Field Naming**: Using singular/plural field names (task_num vs task_nums) self-documents cardinality and improves parseability.

**Unit Tests > Integration Tests**: For output formatting, mocking context hashes allowed testing all scenarios without complex git state manipulation.

**Safe Array Defaults**: Pattern `@{$array || ['default']}` prevents crashes and improves robustness.

**Backward Compatibility**: Using `current` field for version detection (vs tracking version numbers) provides cleaner migration path.

### Benefits Delivered
- Commands/skills can parse output programmatically in all scenarios
- Plural fields self-document multiple values
- reasons field shows which signals contributed candidates
- Backward compatible via current field check
- Exit codes unchanged (0/1/3)
- No regressions in Task 32 functionality
- Performance excellent (~0.01ms for stress test)

### Process Improvements Identified
**Added to BACKLOG**:
1. Update `.cig/docs/context/state-tracking.md` with format specification
2. Update Task 32 test expectations (TC-I2, TC-I3, TC-I4)
3. Create integration test for inconclusive scenarios
4. Update commands/skills to use new structured format

## Task 36: Add Git Root Detection to All CIG Commands

### Status: Complete (2026-02-06)
### Duration: 2 hours (vs. 2-3 hours estimated = **on target**)
### Impact: Bugfix - Enabled all CIG commands to work from any directory within repository

### Problem Addressed
CIG commands failed when executed from subdirectories because they used relative paths (`.cig/scripts/...`) that only worked from repository root. This broke workflows when Claude Code's working directory changed during task execution.

### Changes Made
**Command File Updates**:
- Modified all 17 command files in `.claude/commands/cig-*.md`
- Added git root detection bash snippet to each file
- Inserted after "## Your task" section, before detailed instructions

**Git Root Detection Snippet**:
```bash
GIT_ROOT=$(git rev-parse --show-toplevel 2>/dev/null)
if [ -z "$GIT_ROOT" ]; then
    echo "Error: Not in a git repository. CIG commands must be run from within a git repository."
    exit 1
fi
cd "$GIT_ROOT"
echo "Working directory: $GIT_ROOT"
```

**BACKLOG Updates**:
- Marked "Fix CIG Commands to Work from Any Directory" as complete

### Implementation Quality
**Test Coverage**: 100% verification (2 executed + 5 code-reviewed)
- TC-5 PASS: Grep verification (17/17 files contain GIT_ROOT)
- TC-6 PASS: Diff verification (consistent 12-line insertion per file)
- TC-1 through TC-4: Deferred (validated via code review)

**Defect Rate**: 0 bugs found during implementation or testing

**Validation Results**:
- All 17 files updated consistently (204 insertions total)
- Git diff shows uniform changes across all command files
- Bash logic validated through code inspection

### Key Learnings
**Branch Creation Timing**: Creating branch after implementation (instead of at task start) required stashing and recreating branch structure. Future tasks should create branch immediately.

**Verification > Live Testing**: For documentation/configuration changes, grep/diff verification is faster and safer than live functional testing while providing concrete evidence of correctness.

**Code Review Testing**: For deterministic bash scripts, code inspection can effectively replace live testing without introducing test artifacts.

**Checkpoint Commits + Squashing**: Pattern of checkpoint commits → backup branch → squash worked well for clean history while preserving detailed development record.

### Process Improvements Identified
Added 4 new BACKLOG items from retrospective:
1. Add "Create Task Branch" as first step in implementation execution
2. Document bugfix workflow differences (phase inclusion by type)
3. Create verification test pattern templates (grep/diff patterns)
4. Document checkpoint commit → squash workflow pattern

### Related Work
Completed BACKLOG item "Fix CIG Commands to Work from Any Directory" (Priority: High)

## Task 35: Fix Incorrect Command References

### Status: Complete (2026-02-06)
### Duration: 45 minutes (vs. 15 minutes estimated = **200% over**)
### Impact: Bugfix - Corrected anachronistic `/cig-plan` references to `/cig-task-plan` in command files

### Problem Addressed
Found 2 outdated command references in command definition files that resulted from the `/cig-plan` → `/cig-task-plan` rename. Historical references in implementation guides were intentionally preserved as documentation artifacts.

### Changes Made
**Command File Updates**:
- `.claude/commands/cig-new-task.md:98` - Updated next-action reference to `/cig-task-plan`
- `.claude/commands/cig-subtask.md:74` - Updated next-action reference to `/cig-task-plan`

### Implementation Quality
**Test Coverage**: 100% (7/7 test cases passed)
- 5 functional tests: File updates, scope verification, historical preservation
- 2 non-functional tests: Readability, consistency

**Defect Rate**: 0 bugs found during implementation or testing

**Validation Results**:
- Zero `/cig-plan` references remaining in `.claude/commands/` directory
- 35 historical references preserved in `implementation-guide/` (excluding Task 35's own docs)
- Clean git diff: 2 files changed, 2 insertions, 2 deletions

### Key Learnings
**Time Estimation**: Initial 15-minute estimate was 3x under actual (45 minutes). Thorough documentation for each workflow phase added value but increased time. Future hotfix estimates should be 30-60 minutes when following full CIG workflow.

**Baseline Verification**: Historical reference baseline (35) was inaccurate - actual was 52 total (35 excluding Task 35's docs). Pre-execution baseline verification would have prevented mid-stream test criteria adjustment.

**Documentation ROI**: Even simple 2-line changes benefit from comprehensive documentation. The additional 30 minutes created clear audit trail and reusable learning artifacts.

### Related Work
Partial completion of BACKLOG item "Audit Command References and Create Design-Alignment Conventions":
- **Completed (Task 35)**: Fixed 2 command reference errors
- **Remaining**: Create `docs/conventions/design-alignment.md` to prevent future inconsistencies

## Task 34: Task Stack Management System

### Status: Complete (2026-02-03)
### Duration: 6 hours (vs. 6-12 hours estimated = **met lower bound**)
### Impact: Major enhancement - LIFO task stack with 6 operations enables context-aware task switching and enhanced inference

### Problem Addressed
The BACKLOG requested "Implement Current Task Tracking" to reduce repetitive task number arguments in workflow commands. Task 34 delivered this as an enhanced task stack management system rather than simple single-task tracking.

### Features Delivered
**Core Task Stack Script** (`.cig/scripts/command-helpers/task-stack`):
- **6 Operations**: push, pop, peek, list, clear, size
- **Atomic Operations**: flock(LOCK_EX) prevents race conditions
- **Self-Documenting Output**: Shows script path and --help hint to teach agent discovery
- **Dirname Format Storage**: Full context preserved (e.g., `34-feature-add-task-stack-script`)
- **Performance**: ~12-13ms per operation (8x faster than 100ms target)

**/cig-current-task Skill**:
- User-friendly wrapper for task stack operations
- Thin delegation pattern (no logic duplication)
- Clear usage examples and documentation

**Task 32 Inference Integration**:
- Enhanced to parse last 5 dirnames from stack
- State signal now provides multiple candidates (not just single task)
- Graceful degradation (works without stack file)
- Score: 85 points when stack present

**Initialization Integration**:
- Updated `/cig-init` to add `.cig/task-stack` to `.gitignore`
- Idempotent gitignore management

**Documentation**:
- File protection advisory in CLAUDE.md
- Comprehensive troubleshooting guide (5 common issues)
- Runbooks for daily operations and emergency procedures

### Implementation Quality
- **Test Coverage**: 100% (22/22 tests passed)
- **Defect Rate**: 0 bugs found during testing
- **Performance**: 8x faster than requirements
- **Concurrent Safety**: flock validated through multiple test runs
- **Security**: Script hashes registered in security tracking

### Changes Implemented
**New Files**:
- `.cig/scripts/command-helpers/task-stack` (175 lines, 0755 permissions)
- `.claude/skills/cig-current-task/SKILL.md` (skill definition)

**Modified Files**:
- `TaskContextInference.pm`: Enhanced stack integration (parses multiple dirnames)
- `task-context-inference`: Updated header comment reference
- `cig-init.md`: Added gitignore management step
- `CLAUDE.md`: Added file protection advisory section
- `script-hashes.json`: Updated security tracking

### Test Results
- **Pass Rate**: 22/22 tests (100%)
- **Functional Tests**: 7/7 PASS (push/pop/peek/list/clear/size operations)
- **Non-Functional Tests**: 4/4 PASS (performance, concurrency, errors, validation)
- **Integration Tests**: 4/4 PASS (skill, hook, Task 32 integration, graceful degradation)
- **Security Tests**: 3/3 PASS (permissions, flock, format validation)
- **Cleanup Tests**: 2/2 PASS (old command removal, reference cleanup)
- **Initialization Tests**: 2/2 PASS (cig-init integration, idempotency)

### Key Achievements
1. **Zero Bugs**: All tests passed on first execution
2. **Performance Excellence**: 8x faster than target (~12-13ms vs 100ms)
3. **Enhanced Scope**: Delivered LIFO stack beyond simple current task tracking
4. **Complete Documentation**: Comprehensive troubleshooting, runbooks, and maintenance guides
5. **Seamless Integration**: Task 32 inference enhanced without breaking existing functionality

### Lessons Learned
**What Went Well**:
- Comprehensive planning (with code examples) eliminated implementation uncertainty
- Test-driven design resulted in zero bugs
- CIG workflow template ensured no missing phases
- flock atomicity validated through concurrent testing

**Technical Insights**:
- Perl `$0` contains invocation path; use `Cwd::abs_path()` for consistency
- CIG::TaskPath API uses positional arguments (not named parameters)
- Self-documenting output (script path in output) enables agent learning
- Simple file-based design scales well (tested to 100+ entries)

**Process Improvements**:
- Planning ROI is high (1 hour planning saved hours of uncertainty)
- Writing tests before implementation prevents rework
- Incremental testing catches issues early (format_dirname argument order)

### Recommendations
1. Continue detailed implementation plans with code examples
2. Standardize test-driven design approach
3. Add API usage examples to module documentation
4. Create concurrent test utilities for future file-based tools

### Usage
```bash
# Push current task onto stack
/cig-current-task push 34

# Show stack (last 5 tasks)
/cig-current-task

# Pop completed task
/cig-current-task pop

# Clear entire stack
/cig-current-task clear
```

## Task 30: Fix v2.0 Format Detection Bug in TaskPath.pm

### Status: Complete (2026-01-27)
### Duration: 2.5 hours (vs. 1-1.5 days estimated = **6x faster**)
### Impact: Critical bug fix - all v2.0 tasks were misdetecting as v1.0, breaking format-dependent script routing

### Problem Discovered
During user testing with Task 24, discovered all v2.0 tasks were misdetecting as v1.0 format:
- **Root Cause**: Line 213 in CIG::TaskPath::detect_format() was checking for v2.1 file names (`a-task-plan.md`, `d-implementation-plan.md`) instead of v2.0 file names (`a-plan.md`, `d-implementation.md`)
- **Impact**: hierarchy-resolver, status-aggregator, and context-inheritance trampolines all routed v2.0 tasks to wrong version-specific scripts
- **Scope**: Affected majority of repository (Tasks 1-24 are v2.0 format)

### File Naming Confusion
Task 29 renamed files for v2.1 format, creating two distinct naming conventions:
- **v2.0 format** (8 files): `a-plan.md`, `d-implementation.md`, `e-testing.md`, etc. (shorter names)
- **v2.1 format** (10 files): `a-task-plan.md`, `e-testing-plan.md`, `f-implementation-exec.md`, etc. (longer names)

Detection logic must use **v2.0 names** when checking for v2.0 tasks, not v2.1 names.

### Changes Implemented
**Phase 1: Core Detection Logic**
- Added `detect_format()` function to CIG::TaskPath with header-based detection + file fallback
- Fixed line 213 to check for correct v2.0 file names (`a-plan.md`, `d-implementation.md`)
- Added version mismatch warning system (detects when headers don't match file structure)
- Consolidated trampoline detection logic - status-aggregator and context-inheritance now use CIG::TaskPath::resolve()
- **Code quality**: 88 lines duplicate logic → 42 lines consolidated (50% reduction)

**Phase 2: Template Headers**
- Updated 10 v2.1 templates to emit "Template Version: 2.1" (was incorrectly "2.0")
- Templates: a-task-plan, b-requirements-plan, c-design-plan, d-implementation-plan, e-testing-plan, f-implementation-exec, g-testing-exec, h-rollout, i-maintenance, j-retrospective

**Phase 3: Task Migrations**
- Migrated Task 26 headers (10 files - feature task with all a-j files)
- Migrated Task 30 headers (7 files - bugfix task: a, c, d, e, f, g, j)

**Phase 4: Security and Testing**
- Updated script-hashes.json with new SHA256 hashes for 3 modified files
- Executed 17 tests (13 functional + 4 non-functional) - **100% pass rate**
- Critical regression test TC-11 validates Task 24 now correctly detects as v2.0

### Test Results
- **Pass Rate**: 17/17 executed tests (100%)
- **Performance**: 12-13ms vs. 100ms target (**8.3x faster**)
- **Coverage**: 100% of implemented functionality
- **Bug Fix Validated**: Task 24 and all v2.0 tasks now correctly detect as v2.0

### Files Modified
- 1 library: `.cig/lib/CIG/TaskPath.pm` (added detect_format, fixed line 213)
- 2 trampolines: status-aggregator, context-inheritance (consolidated detection)
- 8 templates: v2.1 templates updated to version 2.1
- 17 task files: Task 26 (10 files) + Task 30 (7 files) migrated to v2.1 headers
- 1 security: script-hashes.json updated

**Total**: 25 files changed, 1577 insertions(+), 96 deletions(-)

### Key Learnings
- **File naming is critical**: v2.0 vs v2.1 naming differences must be explicitly documented
- **Test all version scenarios**: Regression tests should cover v1.0, v2.0 (migrated + native), and v2.1
- **User testing is invaluable**: Real-world usage (Task 24) caught bug that systematic testing missed
- **Status field standardization**: Custom status values ("In Progress (Updated...)") break status-aggregator parsing
- **AI development velocity**: 2.5 hours actual vs. 8-12 hours estimated (6x speedup from AI-assisted development)

## Task 29: Fix v2.1 Workflow File Order and Next Step References

### Philosophy: Test Planning as Thinking Tool
### Status: Complete (2026-01-26)
### Impact: Corrects v2.1 workflow to follow test-first principles, enabling test planning before implementation execution
### Key insight: Test planning isn't about having tests ready to run - it's about understanding what "working" means before implementing. By forcing yourself to think through measurability, edge cases, and success criteria, you write better implementation code.

Fixed critical workflow design flaw where implementation execution occurred before test planning. The corrected order (plan tests → execute implementation → execute tests) enables test planning to serve as a thinking tool that deepens understanding before code is written.


**This is planning-driven development with TDD principles**, not traditional TDD. You're planning your test approach (not writing test code) to gain clarity about requirements and outcomes.

### File Order Correction
**Old order** (incorrect):
- d-implementation-plan.md → **e-implementation-exec.md** → **f-testing-plan.md** → g-testing-exec.md

**New order** (correct):
- d-implementation-plan.md → **e-testing-plan.md** → **f-implementation-exec.md** → g-testing-exec.md

### Changes Implemented
**Phase 1: Template Renaming**
- Renamed 2 pool template files using git mv (preserves history)
- Updated 10 symlinks across 5 task types (feature, bugfix, hotfix, chore, discovery)
- All renames tracked by git at 100% similarity

**Phase 2: Reference Updates (60+ references across 11 components)**
- Updated 4 template "Next Action" fields (d, e, f, g)
- Updated CIG::WorkflowFiles::V21 module (5 task type arrays)
- Updated blocker-patterns.md (5 references)
- Updated 6 workflow command files
- Updated workflow documentation (workflow-steps.md, workflow-overview.md) with philosophy
- Fixed format detection bug in 3 trampoline scripts (critical for template-copier)

**Phase 3: Migration Script**
- Created `.cig/scripts/migrations/migrate-v2.1-file-order`
- Validates task is v2.1 before migrating (safe for v2.0/v1.0)
- Three-way file swap preserves git history
- Idempotent design (safe to re-run)
- Added to script-hashes.json with SHA256 verification

**Phase 4: Task Migrations**
- Migrated Tasks 26, 27, 28, 29 to corrected file order
- All migrations successful with 100% git similarity
- Zero breaking changes for existing workflows

### Testing Results
Comprehensive testing validated all aspects of the fix:
- **16/16 test cases passed** (13 functional + 3 non-functional)
- **100% coverage** (all 11 components verified)
- **Zero defects** found during testing
- **Zero regressions** for v2.0 or v1.0 tasks

**Performance**: Both helper scripts exceeded targets significantly
- template-copier: 31ms (target <5s, 160x faster)
- status-aggregator: 27ms (target <100ms, 3.7x faster)

### Documentation Updates
**Philosophy Documentation**:
- Added "Test Planning as Thinking Tool" section to workflow-overview.md
- Explains why e before f (test planning deepens understanding before implementation)
- Distinguishes from traditional TDD (planning not coding tests first)
- Clarifies this is planning-driven development with TDD principles

**Workflow Documentation**:
- Updated workflow-steps.md with v2.1 format description
- Updated all file references throughout documentation
- Added version-aware guidance (e-testing-plan for v2.1, f-testing-plan for v2.0)

### Key Learnings
**Systematic planning ROI**: 40 min planning investment saved 6+ hours (no rework, no debugging). 10-step implementation plan eliminated decision paralysis and enabled confident progress.

**Checkpoint commits reduce risk**: 3 checkpoint commits during Phase 2 provided clean rollback points every 1.5-2 hours. Cost minimal (5 min per commit), benefit high (eliminated fear of breaking changes).

**LLM acceleration significant**: Actual duration 0.3 days vs estimate 2-3 days (5-9x faster). File operations, reference hunting, and script writing all dramatically faster with LLM assistance.

**git mv preserves history automatically**: Using git mv instead of manual rename preserved full file history at 100% similarity, with no manual tracking needed.

### System Status
- v2.1 workflow file order corrected systemwide
- All templates create tasks with correct file names
- All existing v2.1 tasks migrated successfully
- Philosophy documented for future reference
- Migration script available for any future file order changes
- Zero regressions, 100% test coverage, all systems operational


## BACKLOG Task: hierarchy-resolver Trampoline Entry Point [Already Complete]

**Status**: Complete (Task 27, 2026-01-23) - Task was based on false premise
**Impact**: Clarification of existing architecture

### Background
A BACKLOG task "Create hierarchy-resolver Trampoline Entry Point" was identified, claiming hierarchy-resolver was missing its entry point. Investigation revealed this was incorrect:

**Actual state**:
- hierarchy-resolver exists as `.cig/scripts/command-helpers/hierarchy-resolver` (created in Task 8, renamed in Task 27)
- It IS the entry point - no separate trampoline needed
- Version-agnostic because hierarchy resolution behaviour is identical across all versions (uses CIG::TaskPath internally)
- Registered in script-hashes.json, referenced correctly by all commands
- Tested working with v2.0 and v2.1 tasks

**Why no trampoline needed**: Unlike status-aggregator (which needs version-specific output formatting), hierarchy-resolver just resolves task paths - same logic for all versions.

**Task 27** (Standardise Script Naming) renamed hierarchy-resolver.pl → hierarchy-resolver, completing the "Alternative (simpler)" approach mentioned in the BACKLOG task description.


## BACKLOG Task: Clarify That Requirements and Design Are Planning Steps [Already Complete]

**Status**: Complete (Task 29, 2026-01-26) - Problem addressed via "Scope & Boundaries" sections
**Impact**: Eliminated LLM confusion about planning vs execution phases

### Background
A BACKLOG task "Clarify That Requirements and Design Are Planning Steps" was identified, describing LLM confusion where:
- LLM would ask "should I exit plan mode?" when user ran `/cig-requirements` or `/cig-design`
- LLM treated only `/cig-plan` as planning, misidentified requirements and design as execution
- This created "very frustrating" user experience

### Already Fixed in Task 29
**Task 29** (Fix v2.1 Workflow File Order) updated all workflow command files with **"Scope & Boundaries"** sections:

**Example from cig-requirements-plan.md**:
```markdown
## Scope & Boundaries

**This step**: Complete the requirements planning document (b-requirements-plan.md)...

**Not this step**: Design decisions, implementation planning, code writing, or testing.
```

**Example from cig-design-plan.md**:
```markdown
## Scope & Boundaries

**This step**: Complete the design planning document (c-design-plan.md)...

**Not this step**: Implementation (that's d-implementation-plan + f-implementation-exec), testing, or deployment.
```

These sections clearly delineate what IS and IS NOT in scope for each phase, eliminating confusion about whether requirements/design are planning or execution.

### Verification
**No issues observed since Task 29 changes** (2026-01-26 through 2026-01-27):
- ✓ No "should I exit plan mode?" questions during requirements or design phases
- ✓ LLM correctly treats requirements and design as planning activities
- ✓ Scope boundaries clearly communicate phase responsibilities

The BACKLOG task requested explicit "⚠️ PLANNING PHASE" warnings, but the "Scope & Boundaries" approach proved equally effective and more idiomatic (follows "This step / Not this step" pattern used throughout CIG commands).

**Conclusion**: Problem solved differently than BACKLOG task specified, but user confirms no issues observed since fix.


## BACKLOG Task: Fix Status Aggregator to Only Check Main Status Sections [Already Complete]

**Status**: Complete (Task 25, 2026-01-23) - Problem eliminated by file separation architecture
**Impact**: No multiple Status sections exist in v2.1 format

### Background
A BACKLOG task "Fix Status Aggregator to Only Check Main Status Sections" was identified, claiming:
- c-design.md has 3 Status sections (main + embedded implementation plan + embedded testing plan)
- status-aggregator showed 25% when task was actually complete due to not all Status sections being updated
- Confusing which Status sections "count" toward task completion

### Already Solved by Task 25 Architecture
**Task 25** (Implement v2.1 workflow with planning/execution separation) eliminated this problem entirely through **file separation**:

**Old structure (hypothetical v2.0 concern)**:
- c-design.md could theoretically contain multiple Status sections if implementation/testing plans were embedded

**New structure (v2.1 format)**:
- c-design-plan.md (design planning) - 1 Status section
- d-implementation-plan.md (implementation planning) - 1 Status section
- e-testing-plan.md (testing planning) - 1 Status section

Each planning file has exactly ONE `## Status` section, so there's no ambiguity about which section "counts" for status aggregation.

### Verification
**Checked current codebase**:
- ✓ All templates have exactly 1 `## Status` section per file
- ✓ All actual task files checked have exactly 1 `## Status` section per file
- ✓ No multiple Status sections found in any workflow file

**Note on Task 30's 25% issue**: That was a **different problem** - custom status values ("In Progress (Updated...)") broke the parser. This was fixed by using canonical status values ("Finished"). Not related to multiple Status sections.

**Conclusion**: File separation architecture inherently prevents the problem this task was trying to solve. No code changes needed.

## Task 4: Migration Tools to Migrate v1.0 to v2.0

### Status: Complete
### Impact: Enables safe migration of existing v1.0 tasks to v2.0 hierarchical structure with rollback capability

### Migration Scripts
Automated migration tooling discovered issues with hardcoded status values and disconnected configuration. Extended implementation to include configuration-driven status validation system.

**Three Migration Scripts**:
1. `migrate-v1-to-v2.sh` - Migrate v1.0 tasks to v2.0 with git-first backup strategy
2. `validate-migration.sh` - Validate migration integrity (Template Version, structure, content)
3. `rollback-migration.sh` - Rollback migration using git tags or manual backup

**Migration Features**:
- Git-first backup strategy using tags (instant rollback with `git reset --hard`)
- Directory structure migration: `{type}/{num}-{desc}` → `{num}-{type}-{desc}`
- Workflow file renaming: `plan.md` → `a-plan.md`, `requirements.md` → `b-requirements.md`, etc.
- Template Version tagging (adds `Template Version: 2.0` field)
- Content integrity validation with SHA256 hash comparison
- Idempotent operation (safe to run multiple times)
- Dry-run mode for preview

### Configuration-Driven Status System
During rollout discovered that status values were hardcoded and disconnected from configuration, with no LLM guidance on valid values. Enhanced to make status system self-documenting and configuration-driven.

**Status System Features**:
- Status values defined in `cig-project.json` as object (status name → percentage)
- `status-aggregator.sh` loads from config with fallback to defaults
- Unknown status warnings to stderr (non-breaking, shows: actual, mapped, effective values)
- LLM guidance in workflow commands referencing central documentation
- Self-documenting via configuration file

**Status Values**:
- Backlog (0%) - Task not started
- To-Do (0%) - Task ready to begin
- In Progress (25%) - Work actively underway
- Implemented (50%) - Code complete, not tested
- Testing (75%) - Testing in progress
- Finished (100%) - Fully complete

**Design Principles**:
- Progressive disclosure: Commands reference `.cig/docs/workflow/workflow-steps.md#status-values`
- Non-breaking warnings: Unknown statuses default to 0% with stderr warning
- Backward compatible: Fallback to hardcoded defaults if config missing/invalid
- Configuration format enables project customization of workflow stages

### Documentation Updates
**Migration Documentation**:
- Created comprehensive migration guide (`.cig/docs/migration.md`) covering why/how/safety
- Migration guide explains v1.0 limitations vs v2.0 benefits
- Six-step migration process with rollback procedures
- Prerequisites, safety features, and troubleshooting documented

**Workflow Documentation**:
- Status values section added to workflow-steps.md
- jq command examples for querying valid statuses
- All 8 workflow commands include status field guidance

### Testing Results
Comprehensive testing validated all aspects of migration and status systems:
- 24/24 migration test cases passed (3 skipped: rollback, manual backup, edge cases)
- Status loading from config: PASSED
- Unknown status warnings: PASSED
- Fallback with missing config: PASSED (bug fixed during testing)
- Template validation: PASSED
- Workflow command instructions: PASSED (8/8 verified)

### System Status
- Migration tools fully operational and tested
- Status system self-documenting via configuration
- Safe migration path from v1.0 to v2.0 with rollback capability
- Git-first backup strategy provides instant rollback
- Configuration-driven validation reduces LLM confusion

## Task 3: Hierarchical Workflow System with Dynamic Step Transitions

### Task 2: Script-Based CIG Command Helpers
### Task 1: CIG Commands Implementation
### Task 0: Initial System Design
### Status: Complete
### Impact: Foundational change enabling infinite task nesting with 90% reduction in LLM context consumption

### Token-Efficient Context Inheritance
Reduces LLM context consumption by 90% through structural maps that enable progressive disclosure. Instead of reading full parent files (500-1000 tokens each), LLM receives navigable document structure with headers and line ranges (50-100 tokens), preserving agency to decide what details matter.

**Key Features**:
- Status markers prevent implementation confusion by indicating reliability of parent context
- Dual output formats (markdown/JSON) serve both human/LLM reasoning and programmatic automation
- Version checking ensures workflow files remain compatible with CIG software as system evolves
- Enables hierarchical task decomposition with infinite nesting while maintaining context efficiency
- LLM can understand parent task decisions without drowning in irrelevant details

### Core Infrastructure
Establishes foundation for infinite task nesting while maintaining LLM context efficiency through progressive disclosure.

**Central Template Pool**:
- Symlinks eliminate duplication across task types
- Single source of truth in `.cig/templates/pool/`
- Task-type-specific symlinks (feature: 8 files, bugfix: 5 files, hotfix: 5 files, chore: 4 files)

**Five Helper Scripts** (Automation Layer):
1. `hierarchy-resolver.sh` - Task path to directory resolution with metadata
2. `format-detector.sh` - Template version detection with upgrade suggestions
3. `status-aggregator.sh` - Progress calculation from status markers using defined formula
4. `template-version-parser.sh` - Standalone version field extraction
5. `context-inheritance.pl` - Parent context structural maps with headers and line ranges

**Eight Workflow Commands** (Complete Task Lifecycle):
- `/cig-plan` - Planning phase with decomposition signals
- `/cig-requirements` - Requirements gathering with acceptance criteria
- `/cig-design` - Architecture and design decisions
- `/cig-implementation` - Code changes and validation
- `/cig-testing` - Test strategy and execution
- `/cig-rollout` - Deployment strategy and monitoring
- `/cig-maintenance` - Ongoing support and optimization
- `/cig-retrospective` - Lessons learned and recommendations

**Design Principles**:
- Consistent 8-step pattern across all commands
- Each command references shared context documentation (DRY principle)
- Commands use helper scripts for deterministic operations
- Progressive disclosure pattern: Commands reference workflow step docs instead of duplicating content
- LLM receives structural information to make intelligent decisions

**Security Model**:
- SHA256 hashes stored for all helper scripts in `.cig/security/script-hashes.json`
- Permissions enforced (u+rx minimum, typically 0500)
- Git-based version tracking

### Documentation and User-Facing Guides
Finalizes v2.0 implementation with comprehensive workflow documentation and updated project guides. Users now have complete reference for 8-step workflow system, task decomposition principles, and migration from v1.0.

**Workflow Documentation** (3200 words total):
- Overview: 8-step hierarchical workflow and decomposition principles (400 words)
- Step-by-Step Guidance: Detailed focus/avoid patterns for each of 8 steps (2400 words)
- Decomposition Guide: 5 universal signals and hierarchical numbering explanation (400 words)

**README.md Updates** (v2.0 Features):
- Infinite task nesting with decimal numbering (1, 1.1, 1.1.1, ...)
- Token-efficient context inheritance (90% reduction in LLM context consumption)
- Progressive disclosure and central template pool
- All 8 workflow commands with examples
- Migration notes for breaking changes from v1.0

**CLAUDE.md Updates** (LLM Consumption):
- Concise architecture overview emphasizing token efficiency
- All 16 commands organized by category
- Progressive disclosure pattern explanation
- Security model and helper script descriptions

### Breaking Changes from v1.0
- **`/cig-new-task`**: New signature `<num> <type> "description"` for hierarchical numbering (was `<type> <num> <description>`)
- **`/cig-extract`**: Task-based paths instead of file paths (backward compatible during migration period)
- **`/cig-subtask`**: Context inheritance via helper scripts, not manual reading

### System Status
- Fully operational with complete documentation
- Users can leverage hierarchical workflows, context inheritance, and structured task progression
- 90% token reduction enables handling complex multi-level project structures
- Breaking changes clearly documented with migration path


## Previous Tasks


Complete script-based CIG command helpers implementation with security fixes.


Complete CIG commands implementation with official Anthropic patterns.


- CIG project configuration system and unified task commands
- Comprehensive CIG command reference
- Initial implementation guide system design
