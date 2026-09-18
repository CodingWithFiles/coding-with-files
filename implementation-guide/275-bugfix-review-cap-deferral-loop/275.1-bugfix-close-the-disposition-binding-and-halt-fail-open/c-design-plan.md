# Close the disposition binding and halt fail-open - Design
**Task**: 275.1 (bugfix)

## Task Reference
- **Task ID**: internal-275.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 275
- **Branch**: bugfix/275.1-close-the-disposition-binding-and-halt-fail-open
- **Template Version**: 2.1
- **Review Anchor**: 713c32cc74e94a754620d806fb079a50daa0219d
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Choose the mechanisms that deliver `b-requirements-plan.md` FR1–FR7 inside
`CWF::TaskState`'s existing disposition code, with the fewest new parts.

## Design Priorities
Testability → Readability → Consistency → Simplicity → Reversibility

Subordinate to the standing requirements in this task's `b-requirements-plan.md`:
`R1`–`R4` rank the outcome, these rank how to reach it. See
`.cwf/docs/workflow/workflow-steps/design.md` for how the two lists relate.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## What this design starts from

Measured in `.cwf/lib/CWF/TaskState.pm` at this branch's tip, not taken from the parent's
design:

- **The record's kind is read by three transcriptions at the points of reliance, and none
  verifies.** `closure_refusal` (`:1054`, `:1085`, `:1100`) and `_judge_round`
  (`:1978-1989`) call `_has_unreviewed_code_marker` and `_has_waived_code_review`
  (`:2592-2613`), each with its own heading regex. Only `_disposition_locate` (`:1659`) uses
  `$DISPOSITION_HEAD_RE`, detects duplicates, and is shared by writer and reader. `git grep`
  finds no caller of the two predicates outside those two subs and `t/task-state.t`.
- **The digest is whole-document** (`_disposition_digest`, `:1693`), an absent digest line
  passes (`:1725`), and `_disposition_digest_line` (`:1706`) takes the first `digest` line
  anywhere in the section, ignoring fences.
- **`_judge_round` returns early** for an empty lens set, an unusable roster and
  `ROUND_NONE` (`:1877`, `:1882`, `:1902`), before any disposition is consulted.
- **The reader never returns reason text** (`code_review_disposition_get`, `:1579`): its
  hashref is `kind`, `window`, `why`. The JSON projection (`status-aggregator-v2.1:523-527`)
  omits it; the text projection (`:557-561`) prints `uc $kind`.
- `_wf_file_task_num` (`:2097`) already does `parse_dirname(basename(dirname($path)))` and
  checks the result `/aa`; it then collapses `275.1` → `275` for vintage.
  `CWF::WorkflowFiles::phase_letter_of` (`WorkflowFiles.pm:179`) gives a file's phase letter;
  `TaskState` imports `WorkflowFiles` but not that symbol.

## Key Decisions

### D1 — One verified-disposition judgement, replacing the two heading predicates

**Decision**: a single private `_disposition_state(\@lines, $file_path)` returns a hashref
`{kind, why, window, phase, superseded}`, or `undef` when the file carries no section. It is
`_disposition_locate` in soft mode plus verification plus field extraction. `closure_refusal`,
`_judge_round` and `code_review_disposition_get` all consume it;
`_has_unreviewed_code_marker` and `_has_waived_code_review` are **deleted**.

**`_judge_round` computes it immediately after the unreadable-file and unclosed-fence
returns, and returns it as a fourth value on every later return path** — including the
empty-lens-set, unusable-roster and `ROUND_NONE` returns. Computing it beside the tally would
leave those shapes with no disposition, so a `(Halted)` or unverified record on a phase with
no roster and no lens states would still close. D4 then refuses it whatever the round.

**Rationale**: FR1 requires verification at every point of reliance. A verify call beside each
of three predicate calls would leave three heading transcriptions and three chances to forget
the verify. Routing every reliance through the one locator removes two of the parent FR12's
four transcriptions as a consequence rather than as scope. One read, one judgement — the shape
`_judge_round`'s own comment (`:1839-1842`) argues for. The fourth return value is additive.

**Trade-offs**: the predicates' unit tests in `t/task-state.t` (`:694-708`, `:992`) are
rewritten against the new judgement. The parent's S6 item "move the misplaced comment above
`_has_unreviewed_code_marker`" is **discharged by deletion**: the block's still-true content
is rewritten once, above `_disposition_state`.

### D2 — The digest: record-scoped by the record's own grammar, identity from the path

**Identity.**
- One sub, `_task_num_of_path($path)`, returns the **checked full dotted number** — the parse
  and `/aa` check `_wf_file_task_num` already does. `_wf_file_task_num` calls it and strips to
  the leading component. The two readers become one, and the vintage collapse is one visible
  line.
- `_disposition_identity($file_path)` returns `"task <n> phase <x>"` from
  `_task_num_of_path` and `phase_letter_of(basename)`, or `undef`. The path is first made
  absolute with `File::Spec->rel2abs` — not `abs_path`, so a symlinked task directory keeps
  its own name — so `./f-….md` does not yield `.` as the task directory.
- **Both parts come from the path alone**, so the reader (no phase parameter), the writer and
  the gate cannot disagree. The anchor sha is **not** in the identity (`b-` FR1.5).
- **Writers refuse before splicing** when the identity is `undef`; a record that could never
  verify is not written. The reader and gate report `<no identity>`.

**The record's block.** `_disposition_block(\@lines, $start, $end, $fence)` takes the fence
map `_disposition_locate` already computed and returns the `(open, close)` indices of the
section's fenced run — the close being where that run ends in `fence_map`, never a hand-rolled
backtick match. **The section must contain exactly one fenced block, and that block exactly
one `digest` line.** Zero blocks, an unclosed block or zero digest lines → `<no digest>`; more
than one block, or more than one `digest` line anywhere in the section → `<malformed>`.
`_disposition_digest_line` is deleted; the digest line is found only inside this block.

**Scope.** Heading line through the block's closing fence, minus the digest line, with the
identity prepended. **Lines are hashed terminator-normalised** — each chomped and joined with
`"\n"` — because `_disposition_splice` (`:1774-1777`) moves a file's missing final terminator
onto the section's last line, which is the closing fence; a later append would otherwise
change the fence's bytes and break an honest record.

**Signatures.** `_disposition_digest(\@lines, start =>, end =>, skip =>, identity =>)` and
`_disposition_render(%args)` **croak on a missing required key and on any unknown key**. For
the digest, a missing `identity` hashing as empty would silently re-admit transplanted records
— the attack case — so the check is in the sub, not only upstream.

**Rationale**: ending scope at the record's own closing fence answers `b-` FR1's last-in-file
acceptance without S4, and makes the record self-delimiting: a `# x` inserted between heading
and block stays in scope, so S4's later narrowing extent cannot move the digest out of reach.

**Trade-offs**: prose written after the closing fence inside the section is unbound; nothing
reads it (D5). A second fenced block appended there makes an honest record `<malformed>` —
fail closed, and the route out is a re-halt.

### D3 — Failure classes, and what each point does with them

**Decision**: `why` is one of a closed set.

| `why` | Kind | Meaning |
|---|---|---|
| `<unreadable>` | verification failure | the file exists but cannot be read (existing) |
| `<duplicated>` | verification failure | more than one disposition heading (existing) |
| `<no identity>` | verification failure | the path yields no task number or phase letter |
| `<no digest>` | verification failure | no block, unclosed block, or no `digest` line in it — a truncated record lands here |
| `<malformed>` | verification failure | more than one block or `digest` line in the section |
| `<digest mismatch>` | verification failure | edited, or not this file's — indistinguishable by construction; the message says both |
| `<no window>` | informational | verified, but carries no valid window (existing) |

| Point of reliance | On a verification failure |
|---|---|
| `closure_refusal` | new class `REFUSAL_DISPOSITION_UNVERIFIED => 'disposition-unverified'`, detail `{class => $why}` |
| `_judge_round` | the record is not evidence: a `$members == 0` round is `EVIDENCE_FREE`; otherwise `COMPLETE` is barred |
| `code_review_disposition_get` | `kind` as the heading says, `why` the class, **every `superseded` entry `verified => 0`** whatever its suffix — surfaced, never omitted |
| writers (`set`, `clear`) | refuse, except `→ halted`, which supersedes and records the failure (D6) |

**Rationale**: a new refusal code, because `closure_refusal_explain` keys its remedy on the
class and the remedy differs — the argument that gave the halt its own class. Resolves `b-`
Open Decision 1.

**Legacy digest-less records** (`b-` Open Decision 3): eighteen pre-275 `(Deferred)` records
read `<no digest>`. No special case: the class is literally true and not an alarm word, and a
`(Deferred)` is a bar, so treating it as unverified can only refuse where it previously closed
on `PARTIAL`. Such a phase is re-judged only if re-closed, and its route out is a re-halt.
Exempting digest-less records by age would reopen the absent-digest pass for `(Waived)`.

### D4 — Closure refusal order

1. `ROUND_UNDECIDABLE` floor — unchanged.
2. **Verification failure** (D3) → `disposition-unverified`.
3. **`kind eq 'halted'`** → `code-review-halted`, **for every round shape including
   `ROUND_NONE` and `ROUND_PARTIAL`** (FR2). Moved out of the `ROUND_EVIDENCE_FREE` arm,
   keeping its class and message.
4. The `ROUND_EVIDENCE_FREE` arm, minus the halt clause.
5. The configured layer, reading `kind` from the state: `deferred` matches
   `kind eq 'deferred'`, `waived` matches `kind eq 'waived'`, `reviewed` matches neither.

An unverified `(Halted)` refuses at step 2; only its diagnosis differs from step 3.

**Rationale**: every added step is narrowing. 2 before 3 tells an operator facing a tampered
record so first; both after 1 keep a fence-desynchronised file from being judged on a heading
scan whose fence state is unknown.

### D5 — The record grammar, and fields read only from inside the block

````
## Changeset Review — Code (<Kind>)

**State**: <kind>

<reason, when given>

```text
window <40-hex> phase <x> production <n> cap <n> files <n>     (when known)
superseded <waived|deferred>                                   (zero or more)
superseded <halted|waived|deferred|reviewed> unverified        (zero or more)
digest <12-hex>
```
````

- `<Kind>` gains `Reviewed`. `$DISPOSITION_HEAD_RE` becomes `\A`-anchored with `/aai`, so the
  kind-deciding match cannot case-fold non-ASCII onto ASCII and `\b` is ASCII. `/i` is kept for
  legacy records written in other cases; `/aa` is what makes keeping it safe.
- `code_review_disposition_set`'s `--kind` values stay `halted|waived|deferred`; `reviewed` is
  written only by `clear`.
- **Every machine field is read only from lines inside the block** (D2), each by an anchored
  `/a` pattern. The reason is outside the block, so no reason text can be taken for a field.
- **No `phase` line is rendered.** The phase is a function of the path, which the digest
  binds, so a verified record's phase equals the path's by construction; a rendered copy would
  be a second source that could disagree. FR6's "a halt without a window still names its
  phase" is met by the **reader**: `code_review_disposition_get` returns `phase` from
  `_disposition_identity`, and the text projection prints it when `window` is absent.
- Reason refusals: only `window ` and `digest `, which `b-` FR1.7 requires. No further prefixes:
  confining fields to the block is what makes the list stop growing.
- `$WINDOW_RE` gains `/a` (FR6).

### D6 — Transitions, discharge and supersession

| existing ↓ / new → | halted | waived | deferred | reviewed (via `clear`) |
|---|---|---|---|---|
| halted | ✓ | ✓ | ✓ | ✓ |
| waived | ✓ | — | — | no-op, returns 0 |
| deferred | ✓ | — | — | ✓ |
| reviewed | ✓ | — | — | — (exit `3`) |

- **Verification**: every transition verifies the existing record first, **except `→ halted`**.
  **The exemption's justification is replaced, and the comment at `:1490-1502` is rewritten in
  the same change.** Its current argument — "a stale digest is the NORMAL condition" after a
  resume — was true only of the whole-document digest this design removes; under record scope
  an honest halt stays valid after later edits. The exemption now stands on two grounds only:
  arriving at the strictest state can never be a fail-open, and an unverified predecessor is
  not discarded but recorded as `superseded <kind> unverified`. It is the route out for legacy,
  tampered and old-recipe records, Task 275's own among them (FR5).
- **A duplicated section is not superseded.** The writers use the hard locator, which refuses
  `<duplicated>`; closure also refuses it (D4 step 2), so it fails safe. The route out is to
  remove the extra section by hand and re-halt, and the refusal message says so.
- `clear` keeps verify-before-waiver-short-circuit (`:1608`).
- **Supersession carries forward.** Every rewrite copies the existing record's `superseded`
  lines that match the anchored grammar; non-matching lines are dropped, never copied. When the
  existing record **verified** and its kind is `waived` or `deferred`, one `superseded <kind>`
  line is appended. When it **failed verification**, one `superseded <heading-kind> unverified`
  line is appended and every carried line gains ` unverified` — **idempotently**: a line already
  ending ` unverified` is copied as is. `halted` and `reviewed` superseded while verified add no
  line; neither is a route.
- **`clear`** renders `kind => 'reviewed'` through `_disposition_render` and seals it, instead of
  splicing an empty list. `--reason` becomes optional there, validated when given.

**Rationale**: carrying forward on every rewrite makes waiver → halt → reviewed → halt still
report the waiver (FR4) with one rule. Unverified tagging answers both tamper directions: an
edited `(Halted)`→`(Waived)` becomes `superseded waived unverified`; an edited
`(Waived)`→`(Halted)` becomes `superseded halted unverified`.

**Trade-offs**: a chain grows one line per supersession, each a real, separately sealed event.

### D7 — `(Reviewed)` in the round and in the projections

- In `_judge_round`, `kind eq 'reviewed'` behaves exactly as "no disposition section" (`b-`
  FR3): not in `%REVIEW_TERMINAL`, does not bar `COMPLETE`, not evidence at `$members == 0`.
- **JSON** (`status-aggregator-v2.1`): each workflow file gains `code_review` — `null`, or
  `{kind, window, phase, why, superseded}`, all from `code_review_disposition_get`, which
  returns no reason text by construction (FR6, NFR4).
- **Text**: `reviewed` prints as `DISCHARGED` — true whether the source was a halt or a
  deferral, and not a claim that review happened. `phase <x>` is printed when `window` is
  absent. `superseded: waived, deferred unverified, …` is appended when present.
- **`.cwf/docs/skills/retrospective-extras.md` Step 6a** is amended so the retrospective reports
  `superseded` entries — and flags `unverified` ones — as well as `WAIVED`/`DEFERRED` lines.
  Without it, FR4's retrospective outcome would be printed but never read.

**Rationale**: the discharge record exists for provenance, not judgement; keeping the round the
only judge is how it avoids becoming the retired discharge predicate (parent D11).

### D8 — Installed documentation

- **`.cwf/docs/skills/security-review.md` § "The over-cap halt"**: what the binding detects
  (in-record edits, transplant between files, removal or duplication of the integrity line) and
  what it does not — **deletion of the whole section** and **replay of an earlier honest record
  from the same file's history**, both visible only in `git log -p`. Placed beside the existing
  "detection, not prevention" statement. Also: the Review route writes `(Reviewed)`; the
  transition rule is "a route may not become another route; any record may be superseded by a
  fresh halt"; Gotcha 5's halt refusal is unconditional.
- **`.cwf/docs/glossary.md`**:
  - new entries: `(Reviewed)` / halt discharge — with a note that "discharged" is a display
    label for this record and unrelated to the retired discharge predicate; supersession; the
    `disposition-unverified` refusal class, beside the `waived` token entry;
  - amended: "over-cap halt" (`:900`) says how a halt is resolved and that any record can be
    re-halted; "code-review waiver" (`:916`) says a waiver is never removed **silently** — a
    re-halt keeps it as a `superseded waived` line.
- **`cwf-record-code-review-disposition` POD**: `--clear` rewrites to `(Reviewed)`; `--reason`
  optional there; exit `3` covers a second discharge.

**Rationale**: `b-` NFR4 and FR7. An in-file control cannot close replay — a monotonic counter
needs a store outside the record — so claiming coverage would be the overclaim NFR4 forbids.

## System Design

### Component Overview

- **`_task_num_of_path($path)`** — the one checked full-task-number reader.
- **`_disposition_identity($file_path)`** — the one identity producer.
- **`_disposition_block(\@lines, $start, $end, $fence)`** — the one place the record's block
  and end are found, from `fence_map`.
- **`_disposition_digest(\@lines, %args)`** — sha256 over identity + normalised record lines.
- **`_disposition_state(\@lines, $file_path)`** — locate, verify, extract; the one judgement.
- **`_disposition_verify_digest`** — thin refusal wrapper over `_disposition_state` for writers.
- **`_disposition_render(%args)`** — named, checked arguments; gains `superseded`.
- **Consumers**: `closure_refusal`, `_judge_round`, `code_review_disposition_get`/`set`/`clear`,
  `status-aggregator-v2.1`, `cwf-record-code-review-disposition`.
- **Docs**: `security-review.md`, `glossary.md`, `retrospective-extras.md`.

### Data Flow

1. **Write** (`set`/`clear`): read → identity (refuse if `undef`) → hard locate (refuse
   `<duplicated>`) → `_disposition_state` → transition check (verification required unless
   `→ halted`) → render with carried `superseded` → splice → seal → write.
2. **Close** (`cwf-checkpoint-commit`, `cwf-set-status`): `closure_refusal` → `_judge_round`
   (one read; state computed before every early return) → D4's order.
3. **Advance anchor** (`review_complete`): `_judge_round` → state feeds the `$members == 0` arm
   and the `COMPLETE` bar.
4. **Surface** (`status-aggregator`, retrospective): `code_review_disposition_get` →
   `_disposition_state` → JSON/text → retrospective Step 6a.

## Interface Design

### Changed signatures (all private unless stated)

| Sub | Before | After |
|---|---|---|
| `_judge_round` | `($round, \@lines, $states)` | `($round, \@lines, $states, $disposition)` on every path after the fence check |
| `_wf_file_task_num` | parses the path itself | calls `_task_num_of_path`, strips to leading component |
| `_disposition_digest` | `($lines, $skip_idx)` | `($lines, start=>, end=>, skip=>, identity=>)`, croaks on missing/unknown keys |
| `_disposition_render` | `($kind, $phase, $window, $reason, $digest)` | named `kind, window, reason, superseded, digest`, croaks on missing/unknown keys |
| `code_review_disposition_get` (public) | `{kind, window, why}` | `{kind, window, phase, why, superseded => [ {kind, verified} ]}` |
| `code_review_disposition_clear` (public) | 1 removed / 0 none | 1 rewritten / 0 none-or-waived; refuses `transition` on `reviewed` |
| `closure_refusal` (public) | — | may return class `disposition-unverified` |
| `use CWF::WorkflowFiles` | `load_config config_file_present` | adds `phase_letter_of` |

### Deleted
`_has_unreviewed_code_marker`, `_has_waived_code_review`, `_disposition_digest_line`, and the
whole-document form of `_disposition_digest`.

## Constraints
- Scope: parent S1, S3, S2, S6. No S4/S5 work; D2's fence-bounded scope removes a dependency on
  S4 without implementing it.
- Retired and staying retired: discharge predicate, `Discharged-by:`, confined-pointer test,
  window comparison, `_lens_corroborated` changes (parent D11).
- `halted` and `reviewed` stay out of `%REFUSE_VOCABULARY`; `%REVIEW_TERMINAL` and
  `_marker_digest` unchanged.
- Hash-registered files re-recorded in the same commit; never `recompute-hashes`; recorded
  modes restored.
- Perl core only; `use utf8;`; every new or edited pattern `/a` (or `/aa` with `/i`) and
  `\A…\z` anchored.
- **Cap**: `TaskState.pm` carries most of the change; `status-aggregator-v2.1`, the helper POD
  and three docs are light. Measure the window at the end of S1+S3 before S2; D7's JSON field and
  the glossary are the release valve (`a-` Open Decisions).

## Decomposition Check
- [ ] **Time**: No.
- [ ] **People**: No.
- [x] **Complexity**: one judgement (D1) serving three consumers; the rest are consequences.
- [ ] **Risk**: D2/D3 are the risk and cannot be split from D6.
- [x] **Independence**: D7's projections and D8's docs are separable.

Not decomposing; reasoning as `a-task-plan.md`.

## Validation
- [ ] Every `b-` FR maps to a decision: FR1 → D1–D5; FR2 → D1, D4; FR3 → D6, D7; FR4 → D6, D7;
      FR5 → D6 (`halted → halted` for Task 275's record); FR6 → D5, D7, D1; FR7 → D8 plus the
      rewritten `_disposition_digest` and `:1490-1502` comments.
- [ ] Design review completed.

## Plan Review — design

Plan revision reviewed: `1df3120a005290026f062b53cd936ac87412de8e`
Run key: `1df3120a0052-1789471398`

Capture note: as at `b-`, the first capture stored each reviewer's post-hand-back
acknowledgement; a prompt instruction to end on the report did not prevent it. Each reviewer
was resumed to re-emit its report; `run-attribution: ledger-absent`. See the `BACKLOG.md` entry
on the capture hook.

### Security Review

**State**: findings

Summary: a second fenced block or digest line appended after the sealed record is not defined as a failure, so forged fields can sit beside a verifying record; the reader can report superseded lines from a tampered record as verified history; the re-halt verification exemption keeps a whole-document-digest justification that the new record-scoped digest makes false

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/design/1df3120a0052-1789471398/security.md`

### Best-Practice Review

**State**: findings

Summary: named-argument digest sub does not reject a missing identity key, which would silently hash without identity and re-admit transplanted records; the edited kind-deciding heading regex is exempt from the plan's own /aa-and-anchor rule

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/design/1df3120a0052-1789471398/best-practice.md`

### Improvements Review

**State**: findings

Summary: the halt record gains a rendered phase line that duplicates the path-derived phase the digest already binds; two new reason-prefix refusals guard fields a reason structurally cannot reach; the digest line would be found by both a section-wide and a block-wide scan

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/design/1df3120a0052-1789471398/improvements.md`

### Robustness Review

**State**: findings

Summary: a halt on a phase with no review round can still close unless the verified disposition is computed before the round judge's early returns; an honest record at the end of a file with no final newline breaks when a line is appended; writers have no refusal when the identity cannot be derived; which fenced block is the record is ambiguous

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/design/1df3120a0052-1789471398/robustness.md`

### Misalignment Review

**State**: findings

Summary: disposition block end risks a second fence parser beside fence_map; identity re-parses the task dir beside _wf_file_task_num; glossary lacks the new Reviewed kind, supersession and unverified class

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/275.1-bugfix-close-the-disposition-binding-and-halt-fail-open/plan-reviews/design/1df3120a0052-1789471398/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan 275.1
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
The design was implemented as specified. The digest recipe (sha256 first 12 hex over
heading→closing fence, minus the digest line, prefixed by a path-derived identity) and the
single-producer identity both held under test. The halt clause landed after the
undecidable-fence floor and before the round arms, as designed, and the
unclosed-fence-plus-halt case pins it. Two design details were refined during exec on
reviewer findings: the unverified refusal now names a per-class remedy rather than
prescribing a re-halt every class can take, and the writers refuse an unclosed fence with
the closure gate's own class instead of reaching an internal croak.

## Lessons Learned
The narrow digest extent (heading→closing fence, not to section end) was the right call and
is pinned by TC-3/TC-4, but it leaves text under the disposition heading and after the fence
outside the binding — where a reader following the docs would expect the reason to be bound.
That is finding S1 from the `g-` round, and the fix is a documentation sentence, not a
widening: widening would reinstate the whole-document binding the design deliberately left
behind.
