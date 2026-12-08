<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 318
     Window start: b8a0a7daf64554c508c6ef36767d90759f8decc4   Run key: b8a0a7daf645-1796637934
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — D5 decides one primitive extracted from TaskStack::with_lock; cwf-manage's acquire_update_lock left out of scope.
- misalignment-2: applied — D7 makes the FR7 cutover configurable like REVIEW_PRESERVE_CUTOVER (workflow.closure.round-binding-cutover-task, default 318), with the downstream residual stated.
- misalignment-3: applied — the archived marker is read by read_run_marker(path => …, ttl => 'exempt'), with only the run-id-equals-filename check added.
- misalignment-4: applied — D9 adds the glossary updates (run marker, launch ledger amended; join limit, late report, held report, refresh added). The ledger comment stays true: the ledger gains no field.

Misalignment review: design plan, task 318 (first round on this file).

**What I checked:** the whole design, against the alignment set entries whose `applies-when` holds: glossary, perl, tmp-paths, hash-updates and standing-requirements. I also applied the dead-code plan-time heuristics. I checked the plan's claims against the code: `TaskStack::with_lock`, `cwf-manage` `acquire_update_lock`, `PerlConventions` `%IO_BYTES_EXEMPT`, `read_run_marker` and the ledger functions in `Common.pm`, `IO::print_bytes`, and the cutover constants, `previous_round`, `_lens_corroborated`, `_collect_review_states` and `_round_agrees` in `TaskState.pm`. The changeset window holds only the b- and c- task docs, so it has no code to apply the changeset rubric to.

**Predecessor:** the marker names misalignment, for the requirements phase. Its one finding (refresh should extend the preserve helper's same-marker re-run and the capture record) has been carried through: D4 builds the refresh on that re-run and `preserve_lens`, and D3 keeps the per-family capture record.

**Aligned:** the design reuses `RUN_MARKER_TTL`, `read_run_marker`'s exempt mode, `_compact_ledger`, `begin_review_run`, `preserve_lens`/`preserve_round`, `previous_round`, `$REPORT_TAIL_RE`/`_round_agrees`, `$STATE_LINE_RE`/`@ROUND_LENS_STATES` and `print_bytes`, and all of them exist. tmp-paths (D9) and hash-updates (Constraints) are addressed.

**Alignment-set note:** the header shows `defects: 1`: the `central-template-pool` entry's `applies-when` is truncated. The design touches no template or phase set, so it does not affect this review.

## Findings

1. **The lock helper is left open, and a third flock routine would duplicate two that already exist.**
   - **What is wrong:** the Interface section's `CWF::Common::with_lock` is to be written "only if no existing lock helper fits", and d- is to check the task-stack's flock first. That check is already answerable:
     - `CWF::TaskStack::with_lock` (`.cwf/lib/CWF/TaskStack.pm:215`) does the same open: O_NOFOLLOW|O_CREAT 0600, a regular-file check, and polled `LOCK_NB` up to a bound.
     - But it is exclusive-only, tied to `.cwf/task-stack.lock`, and dies on timeout. D5 needs shared mode, a named file, and fail-open on timeout, so it does not fit as it stands.
     - `cwf-manage`'s `acquire_update_lock` is a second copy.
     - Each copy needs its own `sysopen` exemption in `CWF::Validate::PerlConventions` `%IO_BYTES_EXEMPT` (lines 205–214), because the perl convention routes I/O through `CWF::IO`.
   - **Where:** Interface Design, the `with_lock` bullet; D5.
   - **Fix:** decide it in design. Make one primitive with path, mode, bound and a timeout result. Have `TaskStack::with_lock` delegate to it, and `acquire_update_lock` too if that is cheap. Name the single `%IO_BYTES_EXEMPT` entry that results. Otherwise the plan adds a third copy and a third exemption (dead-code "parallel implementation").
   - Grade: Simple, minor

2. **The FR7 cutover does not say which discriminator it uses, and a hard-coded value would leave the new binding silently off in other projects.**
   - **What is wrong:** D7 scopes the FR7 binding "by the existing task-number discriminator with a new cutover value". `TaskState.pm` has two such discriminators:
     - `REVIEW_PRESERVE_CUTOVER` (274) can be overridden per project at `workflow.closure.preserve-cutover-task`. Its comment (lines 262–286) records why: task numbers are per-project, so a shipped constant leaves a downstream project's gate silently off until it reaches that task number.
     - `PRIVACY_LENS_CUTOVER` (318) is a hard-coded constant.
   - **Risk:** if FR7 copies the privacy pattern, a consuming project below task 318 never gets the round-binding check, and nothing reports that.
   - **Where:** D7, the FR7 bullet; Constraints, "Closure verdicts of committed phases unchanged".
   - **Fix:** name the discriminator. Either use the configurable preserve-cutover mechanism (a new key or the existing one), or state the downstream residual the way the preserve cutover's comment does.
   - Grade: Correct, important

3. **The archived-marker read lists the marker's protections again instead of extending `read_run_marker`.**
   - **What is wrong:** D2 lists every protection the archived marker must get: bounded read, O_NOFOLLOW, regular file, grammar, family, future-date refusal. `read_run_marker` (`Common.pm:1182`) already applies all of them, through `read_text` and `parse_run_marker`. It only differs in deriving its path from the family. Listing the checks instead of naming the function invites a second reader that can drift from the first. NFR3 asks for one notion of the marker.
   - **Where:** D2, the third bullet; D1's `late-unplaceable` refusal.
   - **Fix:** state that the archived marker goes through `read_run_marker` (for example a `path =>` option, with `ttl => 'exempt'`), with the run-id-equals-filename check as the only addition.
   - Grade: Simple, minor

4. **The design changes glossary-defined behaviour and coins terms, but D9 leaves `.cwf/docs/glossary.md` out.**
   - **What is wrong:** the glossary is the source of truth for terms (alignment set, `n/a` applicability). Three of its statements stop being true or complete under this design:
     - "run marker": a marker outside `RUN_MARKER_TTL` "is `expired` and refuses". The constant becomes the join limit, and it no longer decides capture.
     - "launch ledger": the line format is `agent_id=… run=…`, and `CWF::ReviewCapture` "refuses the capture if the ledger names a different run". The design adds `task=` and holds such a report instead of refusing it.
     - b- and c- coin *join limit*, *late report*, *held report* and *refresh*, and none has an entry.
   - **Related:** the `ledger_entry_text` comment (`Common.pm:1220–1223`) says task is deliberately not recorded, because a field with no reader drifts. The design reverses that, with a reason (D2), and the comment needs to change with it.
   - **Where:** D9, which lists only `tmp-paths.md` and `security-review.md`.
   - **Fix:** add the glossary updates (the two entries amended, the new terms defined) to D9, and the comment update to the ledger change in Key Decisions.
   - Grade: Correct, minor

```cwf-review
state: findings
findings: 4
summary: a third hand-rolled flock routine is left open where the task-stack lock could be generalised; the round-binding cutover may be a hard-coded task number that leaves the check silently off in other projects; the archived marker re-lists checks the existing marker reader makes; glossary entries for marker lifetime and ledger refusal go stale
```