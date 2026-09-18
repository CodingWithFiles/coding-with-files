# Review cap deferral loop - Implementation Plan
**Task**: 275 (bugfix)

## Task Reference
- **Task ID**: internal-275
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/275-review-cap-deferral-loop
- **Template Version**: 2.1
- **Review Anchor**: 448e361b72c34e1878f4cac40e73e0aca2665e7d
- **Reviewers launched**: best-practice,improvements,misalignment,robustness,security

## Goal
Implement Review cap deferral loop following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## This plan is a re-run, and it plans only what is not built

`c-design-plan.md` D0 is the governing fact: Task 275's implementation exec already
landed at `008d575c`, and this plan is being written after it. **The previous revision
of this file planned the whole task from scratch and every one of its eleven steps is
now historical.** It is replaced wholesale rather than annotated, because a plan that
mixes shipped steps with pending ones is exactly the artefact D0 exists to prevent.

**Already built — do not re-plan, do not re-derive**: `cwf-record-code-review-disposition`
(four routes, `Getopt::Long`/`Pod::Usage`, five exit codes, registered at
`script-hashes.json:413`); `code_review_disposition_set`/`_get`/`_clear`
(`TaskState.pm:1424/1546/1597`); `_disposition_locate`/`_digest`/`_verify_digest`/
`_render`/`_splice`/`_seal`; `$DISPOSITION_HEAD_RE`, `$WINDOW_RE`,
`%DISPOSITION_TRANSITION`; the `_has_deferred_code_review` split into
`_has_unreviewed_code_marker` + `_has_waived_code_review`; `waived` in
`%REFUSE_VOCABULARY` with its own `closure_refusal` clause; the `breach` record and its
count reordering in `security-review-changeset`; `status-aggregator-v2.1`'s disposition
surfacing; the glossary and `sandboxing.md` entries; `security-review.md` § "The over-cap
halt" with its routes, account, resume and Gotchas.

**Also retired, still**: FR5, AC8, AC9 and AC16 (D11). No discharge predicate, no
`Discharged-by:` field, no confined-pointer test, no window comparison, no change to
`_lens_corroborated`. If this plan appears to call for one, that is an error in this
plan, not permission.

Six pieces of work remain. They are S1–S6 below.

## Files to Modify

### Primary Changes

- `.cwf/lib/CWF/TaskState.pm` — the bulk of it: `closure_refusal`'s halt clause moves
  above the round classification (S2); `_disposition_digest` becomes record-scoped with
  an identity prefix, and an absent digest line stops verifying clean (S1);
  `_disposition_verify_digest` gains callers at the points of reliance (S1);
  `$DISPOSITION_HEAD_RE`, `%DISPOSITION_KIND`, `%DISPOSITION_TRANSITION` and
  `code_review_disposition_clear` gain `reviewed` (S3); two anchored reason refusals at
  the disposition call site (S1); `$WINDOW_RE` gains `/a`, `_disposition_render` renders
  the phase it already takes, and the misplaced comment block moves (S6).
- `.cwf/lib/CWF/MarkdownParser.pm` — the shared level-aware section-extent function and
  the fence-aware heading parse it rests on; `section_bounds` re-expressed on top, with
  its POD and its `:230-248` block comment corrected (S4).
- `.cwf/scripts/command-helpers/cwf-markdown-reader` — `parse_headings` and
  `extract_section` deleted in favour of the library; gains `use lib` (S4).
- `.cwf/scripts/command-helpers/context-inheritance-v2.1` **and
  `context-inheritance-v2.0`** — the duplicated `extract_headers`/`calculate_boundaries`
  pair converges. **There are three copies, not two**: v2.0 carries its own at `:90`/`:117`
  and calls them at `:208`/`:212`; it is registered at `script-hashes.json:353` and
  allowlisted in `.claude/settings.json`, so it is shipped surface (S4).
- `.cwf/lib/CWF/ContextInheritance/Core.pm` — the third copy, and **the decision about it
  is stated rather than taken by default** (S4).
- `.cwf/scripts/command-helpers/cwf-record-code-review-disposition` — `--clear`'s POD
  and its exit-code table for the `(Reviewed)` rewrite (S3).
- `.cwf/scripts/command-helpers/review-report-preserve` — `Over cap` stops being derived
  from an artefact this task no longer writes (S5).
- `.cwf/docs/skills/security-review.md` — `:429`, `:431`, `:433`; the Review row of the
  route table; `--clear`'s described effect (S3, S5).
- `.claude/skills/cwf-implementation-exec/SKILL.md` `:86` and
  `.claude/skills/cwf-testing-exec/SKILL.md` `:84` — the half-swept doc branch (S5).

### Supporting Changes

- `.cwf/scripts/command-helpers/security-review-changeset` — the stale
  "deferred doc diff below (all five reviewers)" rationale at `:641-642`, and
  `doc_pathspec`'s now-dead `include` key (S5).
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — `code_review` reaches
  `--format=json`, not only the text projection (S6).
- `.cwf/docs/reference/cwf-markdown-reader.md` — the two now-false rows of the
  fence/section roster that claims to be exhaustive (S4).
- `.cwf/security/script-hashes.json` — register `retrospective-extras.md`; re-record
  every changed hashed file in the same commit (S5, S7).
- `t/markdownparser.t` (TC-3's replacement fixture oracle, the new function),
  `t/task-state.t`, `t/closure-gate.t`, `t/cwf-record-code-review-disposition.t`,
  `t/cwf-markdown-reader.t` — extend.
- `t/contextinheritance.t` — **rewritten, not extended**. Its four subtests
  (`extract_headers() - extracts all headers with levels and lines`, `- detects h2 and h3
  correctly`, `calculate_boundaries() - sections have start and end`, `- last section ends
  at total_lines`) assert the pre-convergence behaviour of the two subs S4 replaces, and
  they are path-based where the shared function is lines-based. They are rewritten against
  the shared function and gain the fence fixture. `t/phase-set-consumers.t` drives both
  scripts end-to-end (`:316/343/388/443` for v2.1, `:519` for v2.0) and needs no change.

- **Deletes**: `cwf-markdown-reader::parse_headings`, `cwf-markdown-reader::extract_section`,
  `ContextInheritance::Core::extract_headers`, `ContextInheritance::Core::calculate_boundaries`
  **and the copies in both `context-inheritance-v2.1` and `context-inheritance-v2.0`**,
  `doc_pathspec`'s `include` key.

## Three corrections to the design, measured this phase

The design asked for three things to be settled at `d-`. All three were checked against
the source rather than reasoned about, and two of them come out cheaper than the design
assumed. Recorded here because a plan that silently spends less than its design is as
hard to review as one that silently spends more.

**1. D12's reliance points already hold everything the identity needs — no signature
changes.** D12 says `_judge_round` and `closure_refusal` "receive `\@lines` (and a phase
letter) — not a path, not a task number", and leaves `d-` to choose between changing a
signature and moving the verification. Neither is needed. `closure_refusal($file_path,
$phase_letter)` (`TaskState.pm:1029`) and `_judge_round($file_path, $repo_root,
$phase_letter)` (`:1861`) both take the path as their first argument; `\@lines` is an
internal of `_judge_round`, not its input. The task number derives from the path the
same way D4a already derives it, the phase letter is a parameter, and the anchor sha is
read from the same `\@lines` the judgement used, via the existing `find_field_line_lines`
read at `:645`. Every input is in scope at both points. The design's premise was about
the internal variable, not the public entry points.

**2. Three of D14's "seven call sites" are not section-extent calls at all.**
`WorkflowFiles.pm:507`, `TaskPath.pm:629` and `migrations/migrate-v2.1-file-order:93` are
identical streaming reads — `while (my $line = <$fh>)`, looking for
`- **Template Version**:` and stopping at the first `^## ` that is not `## Task Reference`.
They do not compute a section extent; they are `find_field_line($file, $section_re,
$key_re)`, which `CWF::MarkdownParser` already exports and which is already fence-aware.
Converging them onto the new extent function would mean slurping each file into an array
to answer a question the module answers from a path. **They converge onto
`find_field_line` instead** — which is the reuse D14 was reaching for, arrived at one
function earlier. This is a reduction in scope and is stated as one.

**3. The reader's convergence is cheaper than D14 predicted, but the first draft of this
correction overstated why, and the overstatement is recorded rather than quietly fixed.**
That draft said the reader "has `fence_map(\@lines)`, the same call every other consumer
makes". **It does not.** Measured: `fence_map`, `MarkdownParser`, `use lib` and `FindBin`
appear in that file exactly once between them — in the line-11 comment declaring it
self-contained. Fence state is hand-tracked inline in `parse_headings` (`:200-217`) with its
own opener, closer and run-length rules. D14's premise was correct and mine was not. The
accurate statement: **the reader will call `fence_map` once it gains `use lib`**, and on that
footing its two subs are deleted and replaced by library calls — so the swap claim survives,
but it rests on a dependency being added, not on a call already present. Two consequences
that only appear once the premise is stated correctly, both in S4: the reader's
`parse_headings` returns a **list** and is consumed as `my @h = parse_headings($lines)` at
`:351`, `:374` and `:479`, against the library's arrayref return; and the reader's version
starts at `frontmatter_end($lines)`, which the library has no concept of.

This is the same class of unverified figure this plan's predecessor corrected in the design
("17 existing command-helpers"), arriving from the other direction — mine, in a section whose
whole claim is that it measured rather than reasoned. Left standing it would have been a cost
reduction resting on a call that does not exist.

Corrections 1 and 2 change what the decisions cost. Correction 3 now changes only how the
reader's cost is *justified*; the cost itself is one `use lib` larger than stated.

## Implementation Steps

**The ordering is a correctness constraint, not a preference.** S1 before S4: D14's
level-aware rule is strictly narrowing, so a `# x` inserted between a disposition heading
and its fenced block puts the `digest` line outside the located extent — and until S1
lands, an absent digest line verifies clean, which turns a tampering refusal into a pass.
S1 before S3 for the same reason in the other direction: `(Reviewed)` must not enter the
grammar while an unverified record can carry it.

### Step 1 (S1): The binding — record-scoped, identity-bound, and fail-closed

This is D12. It is first because S3 and S4 both depend on it.

- [ ] Test first, and the four properties of FR12 are the test list, one assertion each:
      an edit **inside** the record is detected; an edit **elsewhere** in the document is
      not; the record does **not** verify in a document it was not written for (copy a
      sealed `(Waived)` section into a sibling phase's wf file — it must refuse); and an
      **honest** record still verifies at the point of reliance after the status line,
      the round and `## Actual Results` have been written beneath it.
- [ ] **`_disposition_digest` becomes record-scoped with the identity prepended into the
      hashed buffer**, and takes **named arguments**:
      `_disposition_digest($lines, %args)` with `start`, `end`, `identity` and an
      optionally-absent `skip_idx`. Five positionals with a conditionally-`undef` fourth
      is the shape round 1 removed from `code_review_disposition_set` for the same reason,
      and adding `identity` must not move an existing argument's position.
- [ ] **ONE producer for the identity string, called by the seal and by every verify**:
      `_disposition_identity($file_path, $phase_letter)` in `TaskState.pm`. Three sites
      hand-assembling a hashed string that must agree byte-for-byte is the case where a
      formatting difference makes every honest record refuse, with no diagnosis — and
      under S1 that refusal is a closure refusal. `_disposition_verify_digest` takes the
      producer's result, never the parts.
- [ ] **The identity is `task <n> phase <letter>`, and the anchor sha is NOT in it.** An
      earlier revision of this step bound the anchor too, and two lenses independently
      showed why that is wrong. `anchor_set`'s one caller is
      `cwf-checkpoint-commit:230`, which writes the **next** phase's anchor on every
      checkpoint — so a re-run of a preceding phase rewrites the anchor field of a file
      that may already carry a sealed record. This task is in exactly that state, having
      re-run `b-`/`c-`/`d-`. For `(Waived)` and `(Deferred)` the transition table is empty
      in both directions, so an honest record would become permanently unverifiable and
      the operator's only remaining move would be to hand-edit or delete the section —
      **a control whose only legitimate exit is the action it exists to detect**. Property
      3 is delivered by task number and phase letter alone: those are what a transplant
      between files changes.
- [ ] **What that gives up, stated**: the `- **Review Anchor**:` line is not covered by
      the disposition binding. D12 claimed the identity prefix brought it back inside;
      that claim is withdrawn. It was never covered under record scope, and
      `_marker_digest` remains whole-file for the claim that does cover it.
- [ ] **The identity is read from the DOCUMENT's path, never from the record's text.**
      Task number via `CWF::TaskPath::parse_dirname` on the task directory basename —
      **not** `_wf_file_task_num` (`TaskState.pm:2097`), which deliberately collapses
      `275.1` → `275` because its caller wants the parent's *vintage*. Under S1 that
      collapse would let a record transplanted between a task and its own subtask keep a
      matching identity component. The full dotted number is strictly narrower and is what
      this sink wants; the divergence from `_wf_file_task_num` is recorded at the call
      site so the next reader does not "fix" it into a shared call.
- [ ] **An absent `digest` line stops being a pass.** `_disposition_verify_digest`
      currently `return 1 unless defined $idx` (`:1725`). It becomes a refusal: a
      disposition section with no digest is a record this writer did not produce, and
      after S4 it is also the shape a narrowing extent produces from a tampered document.
      The transition rules are not a substitute for the check — they answer a different
      question.
- [ ] **Verification moves to the points of reliance**: `closure_refusal`, `_judge_round`
      and `code_review_disposition_get`, not only the write path. Writing is the moment
      the adversary controls; reliance is the moment that matters. Cost is one sha256
      over a buffer already resident.
- [ ] **What a failed verification means at each point, stated rather than left to the
      call site**: at `closure_refusal` it is a refusal with its own class (the operator
      must be told the record was edited, not that the round was evidence-free); at
      `_judge_round` the record does not count as a discharge, so a `(Waived)` that fails
      verification does **not** release the anchor; at `..._get` it is a `why` class
      (`<unverified>`), surfaced, never skipped — the same rule the reader already keeps
      for `<duplicated>` and `<no window>`.
- [ ] **`_validate_reason`'s two new refusals go at the disposition call site**
      (`TaskState.pm:1472-1483`), beside the three that are already there — not in the
      shared guard. A reason may not begin `window ` or `digest `: both fields are located
      by scanning the section for their shape and the reason is rendered at column 0 ahead
      of the fenced block, so first-match-wins takes the reason. Added to the shared guard
      they would silently bind `off_record_evidence_set`, whose sink has a different
      grammar — the exact class of error D5 exists to prevent, inverted.
- [ ] **`TaskState.pm:1682-1692`'s comment is rewritten in this same change** (D13). It
      is a standing argument for whole-file scope. D12 accepts its objection as property 2
      and answers it with the identity prefix rather than with scope; left unamended it is
      a documented case for restoring the old scope, and the next reader will find it more
      persuasive than a design file they are not reading. **Its factual claim is also
      false and must not be carried forward**: it says the section "runs to EOF" under the
      section rule. It does so in `f-implementation-exec.md` only because the record
      happens to be written after `## Actual Results` and `## Lessons Learned` — a
      property of write order. A sibling `##` closes it, measured.
- [ ] **Every existing sealed record fails verification after this step, including this
      task's own.** That is the migration cost and it is not a defect: the digest recipe
      changed. The route out is a re-halt — `halt → halt` skips digest verification by
      design (`:1503-1504`) — after which the operator takes a route. **This works for
      every kind only because S3 makes `* → halted` permitted**; without that change the
      route out exists for `(Halted)` alone and a sealed `(Waived)` would strand. **State
      it in `security-review.md` § "On resume" in the same commit**; an operator who meets
      a correct refusal without the sentence will read it as a broken tool.
- [ ] `prove -r t/` green.

### Step 2 (S2): The halt refuses closure unconditionally

This is D2's amendment — the fail-open this round found, and this task's own bug
re-entered through this task's own fix.

- [ ] Test first, and the **`ROUND_PARTIAL` case is the whole point**: a wf file carrying
      terminal lens sections from an earlier round **and** a `(Halted)` section refuses
      closure. Today it closes — the anchor is held but the phase completes, the next
      window widens, and it breaches again. Assert the current behaviour is gone, not
      merely that the new one exists.
- [ ] Also assert: `ROUND_EVIDENCE_FREE` + `(Halted)` still refuses with
      `REFUSAL_CODE_REVIEW_HALTED` (unchanged externally), and no other round shape's
      refusal class moves.
- [ ] **Move the halt clause out of the `ROUND_EVIDENCE_FREE` arm** (`:1047-1054`) to
      **after the `ROUND_UNDECIDABLE` floor (`:1035-1045`) and before the round arms** —
      not "above the round dispatch", which is ambiguous in the direction that loses a
      diagnosis. Hoisting it above the floor would make a fence-desynchronised file report
      `HALTED` on the strength of a heading scan over the one document whose fence state is
      known to be unreliable. It keeps its class and its message. **This is the only
      structural change to `closure_refusal` in the task, and it is narrowing**: it can
      refuse where the code allows, never the reverse.
- [ ] Third assertion, from the placement above: an **unclosed fence plus `(Halted)`** must
      still report `REFUSAL_UNDECIDABLE_FENCE`, not `REFUSAL_CODE_REVIEW_HALTED`.
- [ ] **`halted` still does not enter `%REFUSE_VOCABULARY`.** It is not a policy a project
      configures; it is a transient state an operator resolves. D10's knob is unchanged.
- [ ] **Correct the landed comment at `TaskState.pm:2188`** — it conflates barring
      *completeness* with refusing *closure*, which is the conflation that produced the
      hole. Same commit.
- [ ] `security-review.md:466` (Gotcha 5) currently says a halted phase is refused
      "because the round is evidence-free". That is true only when `$members == 0`. This
      step makes the sentence true unconditionally; **reword it to say so**, rather than
      leaving a correct conclusion resting on a premise that only sometimes holds.
- [ ] `prove -r t/` green; `t/closure-gate.t` is where this lives.

### Step 3 (S3): `--clear` rewrites to `(Reviewed)`; it no longer deletes

This is D11a. Four lenses converged on it in one round.

- [ ] Test first: `--clear` on a `(Halted)` file leaves a `(Reviewed)` section, not an
      absent one; on a `(Deferred)` file the same; on a `(Waived)` file it still returns 0
      and removes nothing (FR6 — a waiver survives the review recorded beside it); a
      second `--clear` over a `(Reviewed)` record exits `3`.
- [ ] **The regression test that matters**: a `(Reviewed)` file **closes**. If the
      qualifier is outside `$DISPOSITION_HEAD_RE` the next write does not find it, appends
      a second section, `_disposition_locate` reports `<duplicated>`, and a phase whose
      code genuinely was reviewed can never close. Assert the close, not just the write.
- [ ] `reviewed` joins `$DISPOSITION_HEAD_RE` (`:1386`), `%DISPOSITION_KIND` (`:1398`) and
      `%DISPOSITION_TRANSITION` (`:1418`): `halted → reviewed` and `deferred → reviewed`
      permitted.
- [ ] **EVERY kind may become `halted`, and this is a correction to the transition table
      as it ships — the deferral loop re-entering through a third door.** An earlier
      revision of this step made `reviewed → *` empty "on the same footing as `waived` and
      `deferred`". It is not the same footing, and the footing it copied is itself wrong.
      Only `(Halted)` refuses at the floor (`:1053`); `waived`/`deferred` refuse only when a
      project configures `refuse-on-states` (`:1084`, `:1096`). So a terminal `(Waived)` or
      `(Reviewed)` **releases the bar and then permanently occupies the one section a later
      breach must write into** — and a later breach in the same phase is reachable by the
      review route's own "split it, review it, carry on" workflow and certain on a phase
      re-run, which is this task's own shape. `--halt` then exits `3`, no bar is written,
      and S2's new unconditional refusal never fires. Meanwhile
      `cwf-implementation-exec/SKILL.md:73` and `security-review.md:431` both instruct the
      agent never to skip the halt, which it now cannot obey. **`%DISPOSITION_TRANSITION`
      gains `halted => 1` in every row**, on the reasoning the file's own comment already
      records at `:1499-1502`: the halt is the strictest state, so arriving at it can never
      be a fail-open.
- [ ] **A halt that supersedes a route must not erase it** — otherwise `* → halted` buys
      safety by spending FR6's waiver-rate honesty. `_disposition_render` emits a
      `superseded <kind>` line inside the fenced block when the record it replaces was a
      route, and `code_review_disposition_get` surfaces it so the retrospective's walk still
      counts the waiver. One rendered line, one reader field.
- [ ] `security-review.md:464` (Gotcha 3) currently states the blanket "turning either back
      into a halt exits `3`". It is reworded in the same commit: a *route* may not become
      another route, and any record may be superseded by a fresh halt carrying a fresh
      measurement.
- [ ] Test: a `(Reviewed)` file that breaches again **re-halts and refuses closure**; a
      `(Waived)` file likewise, and the re-halt's record still names the superseded waiver.
- [ ] **It is not a bar and it is not a waiver**: `_has_unreviewed_code_marker`'s
      alternation stays `(Deferred|Halted)`, `_has_waived_code_review` stays `Waived`,
      and nothing enters `%REVIEW_TERMINAL` (NFR3) — it is not a lens. Assert all three
      negatives; they are what a later reader will assume rather than check.
- [ ] `code_review_disposition_clear` routes through `_disposition_render` with
      `kind => 'reviewed'` instead of splicing an empty list. It keeps its
      digest-verify-before-waiver-short-circuit ordering (`:1608-1613`), which exists so a
      heading hand-edited from `(Halted)` to `(Waived)` is not honoured.
- [ ] `--reason` becomes **optional** for `--clear` and is omitted in the normal case: the
      discharge's evidence is the lens sections, not prose. When given it is validated by
      the same path. `--window` is still not taken.
- [ ] The helper's POD: `--clear` clears the **bar**, not the section. Update SYNOPSIS,
      DESCRIPTION and the exit-code DIAGNOSTICS entry for `3`.
- [ ] `security-review.md`: the route table's Review row (`:441`) says "removes the bar" —
      correct as written, but its record column must now say `(Reviewed)`; and `:446`'s
      "never removed by `--clear`" sentence needs the word *rewritten* beside it.
      D3's NFR2 cost argument in `c-design-plan.md` is already corrected.
- [ ] `.cwf/docs/glossary.md` gains one line for the fourth qualifier, beside the waiver
      entry at `:916`.

### Step 4 (S4): One section-extent function

This is D14 — the owner decision taken at requirements against two reviewers' advice.
The interface below is the part D14 left to `d-`.

- [ ] **The interface, in two levels.** The split is what makes six of the seven sites a
      call swap, and it falls out of the fact that every real consumer already wants the
      whole heading list, not one section:
      ```
      parse_headings(\@lines, $fence, %opt)  -> \@headings   # fence-aware, one pass
            # each: { level, title, line (1-based), idx (0-based) }
            # %opt: from => $idx   (default 0)
      heading_extent(\@headings, $n)   -> ($start_idx, $end_idx)   # 0-based, inclusive
            # terminates at the next heading of SAME OR HIGHER level; EOF if none
      section_bounds(\@lines, $re, $fence) -> ($start, $end) | ()  # re-expressed on top
      ```
- [ ] **`$fence` stays REQUIRED on `section_bounds`.** An earlier revision made it optional
      so the reader could call it without building an array. That would retire a recorded
      by-construction guarantee: `.cwf/docs/reference/cwf-markdown-reader.md:379-387` records
      `CWF::Common::md_section`'s objection to re-deriving section boundaries as **satisfied,
      not superseded**, precisely because `section_bounds` "takes the fence map as an
      argument and cannot run without one". The reader has to build a fence map to be
      fence-aware at all, so the optionality bought nothing and cost a documented property.
- [ ] **`from` is how the reader keeps its frontmatter boundary**, and the alternative is
      refused. `cwf-markdown-reader::parse_headings` scans from `frontmatter_end($lines)`
      (`:197`, `:241-245`) so a `#` inside a leading `---` block is not a heading; the
      module has no frontmatter concept and `section_bounds` scans from index 0. Importing
      frontmatter-skipping into the module would change five existing consumers including
      the review-anchor read that § Constraints calls the widest silent-failure surface in
      the codebase. So the boundary stays the **reader's**: it computes `frontmatter_end`
      and passes `from`. Add a frontmatter fixture to the oracle set — fixtures frozen from
      the reader's current output encode frontmatter-skipping, so without this the
      replacement oracle and the new function disagree by construction.
- [ ] **The shared heading pattern carries `/a` and anchors `\A…\z`**, stated rather than
      inherited. This is the same fail-open class S6 closes on `$WINDOW_RE`, at the pattern
      that will answer "is this a heading?" for every reader in the tree: an unadorned `\s`
      matches U+00A0, so a heading padded with a non-breaking space parses differently from
      CommonMark. `MarkdownParser.pm:100-107` already documents `/a` on the fence patterns
      as load-bearing and the reader's `:184-187` says why. The function inherits three
      fence-**unaware** parsers whose behaviour on these inputs has never been checked.
      **Add one non-breaking-space fixture to the oracle set.**
- [ ] **`section_bounds` keeps its name, its `@EXPORT_OK` membership, its argument order
      and its `($start, $end) | ()` return.** It is re-expressed, not replaced: it has a
      POD contract and external callers, and a rename would be a second change riding on
      this one. `$fence` becomes **optional** — computed internally when omitted — which
      is what lets the reader call it without building an array it does not otherwise
      need.
- [ ] **The level is derived from the matched start line, and a non-ATX match is
      REFUSED**, not defaulted. A default is a permissive read, which is the class this
      whole task exists to close. This is a contract change to a case that is legal today
      with defined behaviour, and it is stated as one in the POD.
- [ ] **Assert the refusal is unreachable for every live caller, don't assume it.** Grep
      every `section_bounds` / `has_section` / `find_field_line*` call site and record the
      regexes passed. The known consumers are `has_section` → `alignment-resolve`;
      `find_field_line_lines` → `TaskState.pm:645`, the **review-anchor read** that
      § Constraints calls the widest silent-failure surface in the codebase;
      `TaskState.pm:2733/2743`, the Status read; `_disposition_locate:1678`; and
      `CWF::Common::md_section`, which shells out to the reader. If any passes a non-ATX
      regex the refusal must not ship before that call site is fixed.
- [ ] **Fail closed at the integrity boundary.** A disposition section whose `digest` or
      `window` line falls outside the located extent reads **unverified** and **not
      discharged**. Test it directly: insert `# x` between the heading and the fenced
      block, assert the refusal. This depends on S1 having landed.
- [ ] **Converge `cwf-markdown-reader`**: delete `parse_headings` and `extract_section`,
      call the library, and adapt the three call sites at `:351`, `:374` and `:479` from a
      list return to an arrayref. It gains the house bootstrap — **`use FindBin;` then
      `use lib "$FindBin::Bin/../../lib";`**, the idiom every one of the twenty `use lib`
      sites under `.cwf/scripts/` uses — named here rather than left as "gains `use lib`",
      because this is the one helper reviewer subagents are permitted to exec on untrusted
      reviewed content, and a path derived from cwd or `PERL5LIB` would make *which*
      `MarkdownParser.pm` loads a function of where it was invoked. It **loses its
      documented self-containment** (`:9-12`); that header claim is **replaced** by a line
      naming the new dependency and its resolution rule, not merely deleted.
- [ ] **Converge all THREE copies of the duplicated pair**, not two:
      `context-inheritance-v2.1:94/121`, `context-inheritance-v2.0:90/117` (called at
      `:208`/`:212`; registered at `script-hashes.json:353`, allowlisted in
      `.claude/settings.json` — shipped surface, not dead), and
      `ContextInheritance::Core.pm:40/79`. `calculate_boundaries` is `heading_extent`
      mapped over the list. All three are fence-unaware, so this is a defect being fixed
      rather than a duplication being removed, and it gets its own fence fixture test.
- [ ] **This is an adaptation, not a call swap, and the conversion is named**:
      `Core::extract_headers` takes a **file path** and streams, returning 1-based `line`;
      `calculate_boundaries` takes `$total_lines` and ends the last section at
      `$total_lines`. The shared pair is 0-based over an array. So each site needs an
      index-base conversion, a last-section-end conversion, and a read-into-lines change —
      on the path that copies heading lines verbatim into the structural map handed to a
      model, which `t/phase-set-consumers.t:351-359` records as a security-relevant
      surface. **Assert the generated structural map is byte-identical before and after**,
      not merely that the heading sets agree.
- [ ] **`Core.pm` is converged, and the reason it is not deleted is recorded.** Measured:
      it has no production caller — both scripts carry their own copies and neither `use`s
      it, so its only consumer is `t/contextinheritance.t`. Converging a module nothing runs
      buys no behaviour, and subtraction would be the better answer. It is not taken here
      because a deletion argument needs `.cwf/docs/dead-code-audit.md` §§ 2-4 run properly,
      and this repo's own audit doc records `context-inheritance-v2.0` as the case where a
      library-only grep missed a live script caller. Filed in `BACKLOG.md`; converging first
      leaves the deletion strictly easier. What is **not** acceptable is converging it
      silently as though it were a live site.
- [ ] **`WorkflowFiles.pm:507`, `TaskPath.pm:629` and `migrate-v2.1-file-order:93` converge
      onto `find_field_line`, not onto the extent function.** See § Corrections 2. All
      three are the same streaming Template-Version read; all three become one library
      call each and stop being fence-unaware in passing.
- [ ] **TC-3's oracle is REPLACED, not retired** (D14, decided). Freeze the reader's
      current heading-scan output as committed fixtures — expected heading sets over
      fixture documents — and assert the shared function against those. That stays
      independent precisely because it no longer shares code with the subject: the oracle
      becomes recorded past behaviour rather than a live second implementation. **Capture
      the fixtures BEFORE deleting `parse_headings`**, or the oracle is generated by the
      code it is meant to check.
- [ ] **The line model stays pinned.** The module contracts for `readline`/`split /^/`;
      the reader splits on `/\r\n|\n|\r/a`. A lone-CR document is one line to the module
      and several to the reader. The shared function's contract names `\@lines` as the
      caller's; the divergence is recorded in the POD as pinned and the lone-CR case is
      declared out of scope in the test file. Converging it is a separate change with its
      own blast radius.
- [ ] **The single-home records are corrected in the same commit, and the rows are the ones
      measured — not the ones an earlier revision of this bullet named.** `:347`
      (MarkdownParser as converged home on both axes) **stays true**. What S4 falsifies is
      **`:348`**, the reader's row — "unchanged, with reason — the oracle" on the fence axis
      and "n/a — reports headings, not section bounds" on the section axis, both retired
      once its two subs are deleted — and **`:355`**, the ContextInheritance row's "out of
      scope … split to a follow-up", which is also the row that already says "and the **two**
      script copies". The rationale prose at **`:357-361`** ("stays unconverged because it is
      the **oracle**") goes with `:348` and must move to the fixture story, or the doc argues
      against the change in the file that records it. **`:383`** is not a row but is
      correctly flagged — and the `$fence`-stays-required decision above is what keeps its
      by-construction claim true rather than needing a replacement.
- [ ] The `=head2 section_bounds` POD (`:513`): new termination rule, level derivation, the
      non-ATX refusal, and the pre-existing stale "Not exported" against a sub that is in
      `@EXPORT_OK`. Plus the block comment at `MarkdownParser.pm:230-248`.
- [ ] `prove -r t/` green — this step touches the most tests.

### Step 5 (S5): The Task 223 residue, swept by class

This is D13, following `docs/conventions/design-alignment.md` § 3 rather than a checklist
restated here. **Scope is every recorded argument that rests on the doc review**, not only
strings containing "223".

- [ ] **`review-report-preserve:356-357`** derives `$over_cap` from the existence of
      `security-review-changeset-$phase-docs.out`, which this task stopped writing. It now
      stamps `Over cap: no` into every preserved report header, including over-cap ones —
      **wrong output today, in this task's own directory**. Replace the derivation with a
      source that still exists: the `# breach ` record in the primary `.out`'s context
      block, which is the one place the fact now lives.
- [ ] **"Derive it from the breach record" is not a specification, and the obvious reading
      reinstates the fail-open one source along.** Today absence reads as "not over cap"; a
      substring match on an artefact that *also* carries the diff body and a legend line
      reading `#   breach window <sha> phase <a-j> …` (`security-review-changeset:1332`)
      would flip the header on the legend itself, on any diff hunk touching the docs that
      describe the record (this task edits several), or on a preserved report quoting it.
      **The match is anchored, whole-line, and confined to the `# changeset-context:`
      block**: `\A# breach window [0-9a-f]{40} phase [a-j] production \d+ cap \d+ files \d+\z`.
- [ ] **Keep the `$opt{family} eq 'changeset'` guard** the first draft of this bullet
      dropped — the plan family has no changeset `.out` to read at all.
- [ ] **A missing or malformed source is not a measured negative.** The field gains a third
      value, `unknown`, and a duplicated or unparsable record yields `yes` — the safe default
      for a header whose whole purpose is to flag an unreviewed changeset. Negative case:
      an `.out` whose **diff body** contains the literal record still stamps the value the
      context block gives.
- [ ] **§ 3 step 5 is load-bearing here**: re-run a representative skill and grep the
      **generated output**, not the source. A source-level grep cannot catch a value
      computed at runtime — the Task 59/90 regression class, which the convention records
      by name and which this defect is a fresh instance of.
- [ ] **`security-review.md:429/431/433`.** `:429`'s last sentence still says the
      doc-scoped artefact "deliberately does not carry the record"; there is no doc-scoped
      artefact. `:431` and `:433` are worse than stale — they are **inverted**: both argue
      the round is not evidence-free *because the doc review supplies terminal lens
      sections*. With no doc review the round is evidence-free and the gate does bar it.
      The conclusions survive; the reasons do not.
- [ ] **`TaskState.pm:1442-1445`** gives the same withdrawn premise as the recorded reason
      for the window-optional rule. **The rule survives and is correct** — D2's
      `$members > 0` path is its live justification — but a comment defending a safety rule
      with a false premise is how the rule gets deleted by the next reader who checks the
      premise. Which is exactly what happened to D2's own first argument this round.
- [ ] **Both exec SKILLs are in a half-swept state**:
      `cwf-implementation-exec/SKILL.md:86` and `cwf-testing-exec/SKILL.md:84` still route
      the best-practice lens at "an exit-2 breach, a deferred doc `.out` with `D` > 0
      (Task 223…)", while `:72`/`:70` of the same files already say no reviewer runs.
      Sweep both branches.
- [ ] **`security-review-changeset`**: the comment at `:641-642` still says the
      `doc_pathspec` hashref is reused "for the cap count here and the deferred doc diff
      below (all five reviewers)". There is no diff below. And the hashref now has one
      live key — `include` (`:1667`) is dead — so `doc_pathspec` returns the exclude
      pathspec alone. **`doc_pathspec` itself stays**: it discounts task-doc markdown from
      the production count, which is cap arithmetic and has nothing to do with who reviews
      what (`:778` already says so).
- [ ] **`security-review-changeset:1282` still says "ONE block, three record types"** while
      its own legend at `:1326-1332` enumerates six (`anchor`, `window`, `verdict`,
      `excluded`, `dropped-rule`, `breach`). Round 1 of the previous plan carried this fix
      and `008d575c` landed the `breach` record without it. It is in the same sub as the
      `:641-642` comment and squarely inside this step's stated scope. **Spot-check the rest
      of round 1's doc-side bullets against HEAD rather than inferring them from the commit**
      — § "Already built" is load-bearing for what this plan does not re-plan, and this is
      one item where it was wrong.
- [ ] **`extra_sweep` at `:535` stays, and this is a decision, not an oversight.** It
      removes a stale `…-docs.out` left by a pre-275 run. Deleting the sweep would leave
      those artefacts on disk where a future reader — or a future `review-report-preserve`
      — could take one for a live signal. Record the reason at the line.
- [ ] **Register `.cwf/docs/skills/retrospective-extras.md` in `script-hashes.json`.** It
      gained a mandatory behavioural step in this task ("each one is reported, never
      summarised away") and has **zero** entries, while seven siblings under
      `.cwf/docs/skills/` are registered. The project rule is that a document binding agent
      behaviour is in effect a script; this task registered `sandboxing.md` in the same
      diff for exactly that reason.

### Step 6 (S6): Four fixes cheaper to make than to file

Each is smaller than the backlog entry that would carry it. Grouped, not scattered
through the steps above, so the diff reads as what it is.

- [ ] **`$WINDOW_RE` gains `/a`** (`TaskState.pm:1396`). `\d` without it matches Unicode
      digits, so a window carrying Devanagari or fullwidth digits passes a grammar written
      to be exact. The pattern's own comment argues for anchoring against exactly this
      class of laxity. One flag, and it fails **open** without it.
- [ ] **The misplaced comment block moves** (`TaskState.pm:2561-2585`). Twenty-five lines
      documenting `_has_unreviewed_code_marker` — its rename, its measured cost, the
      `(Waived)` asymmetry, why it returns the qualifier — sit above
      `_has_waived_code_review` (`:2592`), which has its own four-line comment beneath
      them. Move the block to `:2602`, above the sub it describes.
- [ ] **`_disposition_render` renders the `$phase` it already takes** (`:1737-1740`). It is
      a dead parameter today. Rendering it is the right half: a `--halt` recorded on a run
      that could not derive its window carries no phase at all, and the reader surfaces
      `<no window>` with nothing else to say. One `push @out`. **It does not become an
      identity source** — S1 reads identity from the document, deliberately (D12).
- [ ] **`code_review` reaches `--format=json`** (`status-aggregator-v2.1:523-527`). The
      walk at `:310` already computes it and the text projection at `:557` already prints
      it; the JSON projection drops it on the floor. A machine consumer therefore cannot
      see a waiver at all, which is the visibility FR6 exists to guarantee. One field in
      the map. `undef` encodes as JSON `null`, matching the `percent`/`progress` rule the
      block's own comment states.

### Step 7 (S7): Sweep and gates

- [ ] `prove -r t/` green.
- [ ] Re-record every changed hash-registered file in the same commit
      (`.cwf/docs/conventions/hash-updates.md`). **`cwf-manage recompute-hashes` is not
      the route** — it turns a tampering signal into a no-op.
- [ ] `cwf-manage validate` clean. Any permission drift clamped with
      `cwf-manage fix-security` on sight; after editing a `.cwf` script, chmod to the
      **recorded** mode, not a bumped `0700`.
- [ ] Grep the repo for the retired symbols (`parse_headings`, `extract_section`,
      `extract_headers`, `calculate_boundaries`) and for `docs.out`. **The grep must come back
  clean including `context-inheritance-v2.0`** — an earlier revision of S4 named only two of
  the three copies, and this sweep is what would have found the third mid-exec.
- [ ] Re-run a representative exec skill and grep its **generated** output for
      `Over cap:` (S5's § 3 step 5).

## Code Changes

Two shapes are worth stating; everything else is ordinary and `c-design-plan.md` carries
the contracts.

### The digest — scope and identity

```perl
# Before: the whole document minus the digest's own line.
sub _disposition_digest {
    my ($lines, $skip_idx) = @_;
    my $buf = '';
    for my $i (0 .. $#$lines) { next if defined $skip_idx && $i == $skip_idx;
                                $buf .= $lines->[$i] }

# After: the RECORD's lines, with the identity read from the DOCUMENT prepended.
sub _disposition_digest {
    my ($lines, $start, $end, $skip_idx, $identity) = @_;
    my $buf = $identity;                       # "task <n> phase <x> anchor <sha>\n"
    for my $i ($start .. $end) { next if defined $skip_idx && $i == $skip_idx;
                                 $buf .= $lines->[$i] }
```

Property 1 and property 2 follow from the scope; property 3 from the prefix, which is
what makes a transplanted section fail; property 4 from property 2 — the closure gate and
the retrospective read the file long after the status line, the round and
`## Actual Results` are written beneath the record, and under whole-document scope no
honest waiver could ever verify there.

### The extent rule

```perl
# Before (MarkdownParser.pm:249): terminates on /^## / only — hardcoded level 2.
return ($start, $i - 1) if $line =~ /^## /;

# After: the level comes from the matched start line; terminate at same-or-higher.
return ($start, $i - 1) if $level_of{$i} && $level_of{$i} <= $start_level;
```

A `#` does not close a `##` section today and a `###` does not either — the first is
wrong on its own terms, the second is the case this task is guarding against.

## Test Coverage
**See e-testing-plan.md for complete test plan**

Named here only so the steps have something to point at: `t/task-state.t` (S1, S3, S6),
`t/closure-gate.t` (S2 — it already carries `(Deferred)` fixtures to extend),
`t/cwf-record-code-review-disposition.t` (S3), `t/markdownparser.t` (S4, including TC-3's
replacement fixture oracle), `t/cwf-markdown-reader.t` (S4), the **new**
`t/context-inheritance.t` (S4), `t/security-review-changeset.t` (S5).

**`e-` is behind the implementation and must be re-run, not extended.** It still carries
the superseded Task 223 contract; TC-22 ("same-kind refused") and TC-33 (unconditional
breach record) have been outrun by what shipped; TC-46d/46e currently encode the
absent-digest pass that S1 inverts, so they must invert with it; and TC-35/TC-36 are named
but were never written.

**Every step above is test-first, and the negative cases are the substance**: the
transplanted record (S1), the `ROUND_PARTIAL` close that must stop happening (S2), the
`(Reviewed)` file that must still close (S3), the `# x` insertion that must read
unverified (S4), and the three assertions that `(Reviewed)` is neither a bar, nor a
waiver, nor a lens (S3).

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation (round 1, superseded by round 2 below)

Round 1 reviewed plan revision `6db69503ede4` and ran to five `findings` verdicts, all
applied. Its subject was the from-scratch plan this revision replaces, so its findings
are historical rather than open: the window grammar's anchoring, canonicalised path
confinement, structured refusal kinds, the `--halt` flag, the library-call successor
resolution, the deterministic retrospective surfacing, the breach-record reordering and
the `waived` predicate clause all shipped in `008d575c`. Retained as evidence; **States
stripped to prose** so the classifier does not read a superseded round as this phase's.

Two of its records are worth carrying forward as method rather than as findings. Its
mechanical check flagged two paths that did not resolve; both were files the task
created, and neither was a defect. And one reviewer claim was measured rather than
adopted — the design's "17 existing command-helpers use `Getopt::Long`" was **1**,
against 8 hand-parsers; the figure is now **2**, this helper having landed.

## Plan Review — implementation

Plan revision reviewed: `e638bd17e65f537f6c91b41e039f14fe18858981`
Run key: `e638bd17e65f-1789126183`

### Security Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/implementation/e638bd17e65f-1789126183/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/implementation/e638bd17e65f-1789126183/best-practice.md`

### Improvements Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/implementation/e638bd17e65f-1789126183/improvements.md`

### Robustness Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/implementation/e638bd17e65f-1789126183/robustness.md`

### Misalignment Review

**State**: findings

Report: `implementation-guide/275-bugfix-review-cap-deferral-loop/plan-reviews/implementation/e638bd17e65f-1789126183/misalignment.md`

**All five lenses returned `findings`; `run-attribution: ok`. Every finding was applied.**
Two changed what gets built, and both were verified against source before acting:

**The discharge record re-entered the deferral loop through a third door.** Security found
that a terminal `(Reviewed)` releases the bar and then permanently occupies the one section a
later breach must write into — `--halt` exits `3`, no bar is written, and S2's new
unconditional refusal never fires. Checking the footing it was copied from showed the same
hole in the shipped table for `(Waived)`. `%DISPOSITION_TRANSITION` now permits `* → halted`
throughout, on the reasoning `TaskState.pm:1499-1502` already records, with a
`superseded <kind>` line so FR6's waiver rate survives being superseded.

**The anchor left the identity prefix.** Security and robustness converged on it from
different directions: `anchor_set`'s one caller rewrites the *successor's* anchor on every
checkpoint, so a phase re-run — this task's own shape — rewrites the anchor of a file that
may already carry a sealed record, and with an empty transition row an honest `(Waived)`
becomes permanently unverifiable. Security's framing is the argument: *a control whose only
legitimate exit is the action it detects trains the behaviour it was built to catch.*
Property 3 is delivered by task number and phase letter alone; what is given up is stated.

**Three lenses independently caught the same error of mine**, and one named the part that
mattered: I wrote "**Measured**: there is no test file for `CWF::ContextInheritance::Core`"
against a claim that is false. `t/contextinheritance.t` exists and calls both subs S4 deletes;
my grep pattern was `context-inh`, which an unhyphenated filename does not match. As
robustness put it, the word "Measured" is what stops the next reader checking. Best-practice
caught a second one in the same section — § Corrections 3 claimed the reader already calls
`fence_map`, and it does not; `use lib`, `FindBin` and `MarkdownParser` appear in that file
once between them, in the comment declaring it self-contained. D14's premise was right and
mine was wrong. Both are recorded as errors in the plan rather than edited away, because a
"measured" section that quietly self-corrects is worth less than one that shows its misses.

**One decision reversed on a reviewer's reading.** Misalignment showed that making
`section_bounds`' `$fence` optional would retire a recorded by-construction guarantee —
`md_section`'s objection to a second markdown parser is satisfied *because* `section_bounds`
cannot run without a fence map. `$fence` stays required; the reader builds one anyway.

**One finding applied as a stated decision rather than the change it asked for.** Improvements
measured that `CWF::ContextInheritance::Core` has no production caller at all, so converging
it buys no behaviour and deletion is the better answer. It is still converged — leaving one
fence-unaware copy would contradict the step declaring the defect fixed — and the deletion is
filed in `BACKLOG.md` with the reviewer's own caveat as the reason: a deletion argument needs
`dead-code-audit.md` §§ 2-4 run properly, and this repo's audit doc records
`context-inheritance-v2.0` as the case where a library-only grep missed a live caller.

**Mechanical check**: five findings, all adjudicated as non-defects — four `path-advisory`
entries that are line-suffixed citations (`TaskState.pm:1424/1546/1597`,
`migrations/migrate-v2.1-file-order:93`) or test files whose real names were then corrected
in this round, and one `symbol` entry listing Task 266's own task-directory prose as live
references to `parse_headings`.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All eleven planned steps (S1-S11) executed; per-step detail is in
`f-implementation-exec.md` § "Step Results". No step was dropped or substituted.

## Lessons Learned
All eleven planned steps executed as written; the deviations were additions, not departures.
The plan did not anticipate the round-taxonomy change, which was forced by the contract
reversal rather than by anything wrong here.

This file's own commit (`0dc151fc`) became the review anchor for `f-`, and — because
`cwf-checkpoint-commit` is forward-only — stayed the anchor for `g-` too, until it was
rewritten by hand. A plan phase's checkpoint ending up as the anchor for two exec phases is
the third shape of the anchor defect, discovered by this task on itself.
