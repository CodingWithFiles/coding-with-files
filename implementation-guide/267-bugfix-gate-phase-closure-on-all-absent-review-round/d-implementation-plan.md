# Gate phase closure on an all-absent review round - Implementation Plan
**Task**: 267 (bugfix)

## Task Reference
- **Task ID**: internal-267
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/267-gate-phase-closure-on-all-absent-review-round
- **Template Version**: 2.1
- **Review Anchor**: 885b258372c7b1d8808d994f99d6af943d358c81
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Implement the evidence-free-round closure gate per [Key Decisions](c-design-plan.md#key-decisions)
D1–D8 and [Functional Requirements](b-requirements-plan.md#functional-requirements) FR1–FR6.

**Prohibitions restated in full** (a cited prohibition reads as permission):

- Do **not** add `capture-absent`, or any marked state, to `%REVIEW_TERMINAL`.
- Do **not** change `review_complete`'s observable behaviour, including its `Report:`
  corroboration and its deferred-code check.
- Do **not** add a second roster parser or a second phase-letter regex.
- Do **not** add an `exit` anywhere on the post-commit anchor path in `cwf-checkpoint-commit`.
- Do **not** print a marker's `reason` text into **any** agent-read channel — the two gate
  diagnostics and **both** of the marker helper's own outcome messages included.
- Do **not** sanitise a bad marker reason — croak on it.
- Do **not** add a `git` subprocess to `cwf-set-status`. The refusal decision needs none.

**Two design decisions were corrected by this phase's review and supersede `c-`**, which is
recorded here rather than left as a contradiction between the two files:

1. **`%PHASE_BEARS_REVIEW` is not built.** `c-` D1 proposed a hand-maintained
   `qw(b c d f g)` set. It is replaced by a *recorded-launch* test computed from values the
   walk already holds (Step 2). The set had no mechanical oracle to drift-test against — the
   three declaring sites are Markdown that never writes a phase letter — and it conflicted
   with `b-` AC5.5.
2. **The round digest binds the wf file, not the lens states.** `c-` D5's states digest is
   **constant** in the only branch that consults it: an evidence-free round is by definition
   all-non-terminal, so a fixed roster of `capture-absent` lenses hashes identically every
   round and a round-1 marker would silently exempt every later round. `c-` recorded that as
   an edge case; it is the default case. Step 3 digests the file instead.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

**Patterns to copy, named so nothing is invented**:
- New helper → `.cwf/scripts/command-helpers/cwf-record-reviewers` (argument loop, `-f`
  guard, validation delegated to `CWF::TaskState`, `eval { …; 1 } or do { … }`, both
  outcomes printed distinctly, POD with SYNOPSIS/OPTIONS/EXIT STATUS/SEE ALSO).
- New `## Task Reference` key → `reviewers_launched_get` / `reviewers_launched_set` and
  `_task_reference_set` / `_task_reference_key_scan`.
- New `CWF::WorkflowFiles` sub → `phase_stem_of` (same file, same `\A[a-j]-` shape, `undef`
  for a non-phase-shaped name, added to `@EXPORT_OK`).
- Registration → the `cwf-record-reviewers` entry in `.cwf/security/script-hashes.json`
  (`path` / `permissions` `0500` / `sha256`). **That is the only registration site**: see
  Step 9.

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/TaskState.pm` — the vocabulary and the judgement. Add the five `ROUND_*`
  and four `REFUSAL_*` constants; extract `_judge_round` from `review_complete`; add
  `review_round_state`, `closure_refusal`, `off_record_evidence_get`,
  `off_record_evidence_set`, `_marker_digest`; extend `@EXPORT_OK`.
- `.cwf/lib/CWF/WorkflowFiles.pm` — add `phase_letter_of`; extend `@EXPORT_OK`.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — one pre-write `closure_refusal`
  branch between phase-file resolution and `status_set`; `exit 4` on refusal.
- `.cwf/scripts/command-helpers/cwf-set-status` — the same branch, gated on the new status
  being terminal, a derivable phase letter, **and** the target resolving inside a task
  directory; `exit 4` on refusal.
- `.cwf/scripts/command-helpers/cwf-mark-off-record-evidence` — **new**. `--file=`,
  `--phase=`, `--reason=`.

### Supporting Changes
- `.cwf/docs/skills/checkpoint-commit.md` — the single normative statement (D6); **and**
  § "Manual Procedure (reference)" step 1 rewritten to set the status through
  `cwf-set-status` rather than by hand (D4).
- `.cwf/docs/skills/security-review.md` — one citation with a gist.
- `.cwf/docs/skills/plan-review.md` — one citation with a gist.
- `.cwf/docs/glossary.md` — **off-record evidence marker** entry (D6), cross-referenced from
  `acknowledgement`.
- `.cwf/security/script-hashes.json` — a **new** entry for the helper and a **new** entry for
  `checkpoint-commit.md` (verified absent from the manifest); updated `sha256` for
  `security-review.md`, `plan-review.md`, `glossary.md` (all three verified **present**, so
  this is unconditional), `cwf-checkpoint-commit`, `cwf-set-status`, `TaskState.pm` and
  `WorkflowFiles.pm` as applicable.
- `t/checkpoint-anchor.t`, `t/cwf-set-status.t`, and a new `t/closure-gate.t`. `e-` owns the
  case list; this plan only names where they land.

**`.claude/settings.json` is NOT edited.** `cwf-claude-settings-merge`'s `partition_manifest`
derives `Bash(<path>:*)` for every `.cwf/scripts/command-helpers/<name>` entry in
`script-hashes.json` and `merge_allow` dedupes it in, so the manifest entry in Step 7 **is**
the allowlist registration. A hand-written entry would be a second source for one fact.
Ordering constraint from the same function: it skips a manifest entry whose `-e $path` is
false, so the helper must exist on disk before the owner runs the merge.

<!-- No named symbol is deleted: review_complete keeps its name, signature and behaviour,
     and every existing export stays. No **Deletes** line. -->

## Implementation Steps

### Step 1: The failing test first
- [ ] Write the regression case **before** any production change: a fixture wf file for a
      phase with a recorded roster whose lenses are all `capture-absent`, closed through
      `cwf-checkpoint-commit`, asserting refusal. `t/checkpoint-anchor.t` already runs the
      helper end-to-end in a synthetic repo, so this costs a fixture, not a rig. It must
      **fail** against current `HEAD` (`b-` AC6). Record the observed failure output in
      `f-implementation-exec.md`; a case that passes before the fix tests the wrong thing.

### Step 2: `CWF::TaskState` — vocabulary and judgement
- [ ] Add a `use constant` block: `ROUND_COMPLETE`, `ROUND_EVIDENCE_FREE`, `ROUND_PARTIAL`,
      `ROUND_NONE`, `ROUND_UNDECIDABLE`, and `REFUSAL_EVIDENCE_FREE`,
      `REFUSAL_UNDECIDABLE_FENCE`, `REFUSAL_UNDECIDABLE_ROSTER`, `REFUSAL_MARKER_UNUSABLE`.
      Export all nine.
      **Gotcha**: `use constant` names are inlined subs and do **not** autoquote-safely as
      hash keys — a message table must write `REFUSAL_EVIDENCE_FREE() => …` or
      `+REFUSAL_EVIDENCE_FREE`, or it silently keys on the literal name.
- [ ] Extract `_judge_round($file_path, $repo_root, $phase_letter)` from `review_complete`,
      preserving **all five** existing guards **in this order**:
      1. `croak` on a phase letter outside `a-j`;
      2. **empty or unreadable file → `ROUND_UNDECIDABLE`.** `_read_lines` returns `()` for
         empty, missing *and* unreadable alike, so this is the gate's answer for "the wf file
         could not be read" — it must gate, not pass;
      3. unclosed fence → `ROUND_UNDECIDABLE`;
      4. **`unless @$expected` → `ROUND_UNDECIDABLE`.** This guard exists because an empty
         lens map would otherwise read TRUE for a file with no review record at all. The new
         tally does **not** subsume it: with an empty override and terminal sections,
         `%want` is `keys %$states`, `$full == $seen`, and the round would newly read
         `ROUND_COMPLETE`. It must run **before** the recorded-launch test so
         `t/checkpoint-anchor.t`'s existing empty-set case keeps proving it whatever shape
         its fixture has;
      5. unusable roster → `carp` + `ROUND_UNDECIDABLE`.
- [ ] **The recorded-launch test replaces `%PHASE_BEARS_REVIEW`.** A phase bears a round when
      the file carries evidence that one was launched: a **usable roster**, **or** at least
      one lens with a recorded `**State**:` line. Neither → `ROUND_NONE`.
      Three reasons this is the right discriminator, all of them from `b-`:
      - it is FR1's own wording ("the phase launched at least one reviewer");
      - it covers `a`, `e`, `h`, `i`, `j` for free, without a constant to maintain;
      - **the `**State**:` qualifier is load-bearing.** `_collect_review_states` sets a shape
        on a bare `## Security Review` heading with no state line, so a `j-retrospective.md`
        quoting that heading as prose would otherwise tally zero members and be **refused**
        closure — a new false failure on a phase that has no review concept.
      Accepted loss, stated: a review-bearing phase whose sections **and** roster line were
      both removed reads `ROUND_NONE`. The roster is written at MAP launch and alone makes
      the denominator non-empty, so section deletion with the roster intact is still caught.
- [ ] **Change the loop from early-return to a tally.** Over the union denominator, count:
      lenses seen; lenses whose recorded state is in `%REVIEW_TERMINAL` (**membership only**);
      lenses passing the full test (membership **plus** the shape's `Report:` corroboration).
- [ ] Classify, in this order:
      1. no recorded launch → `ROUND_NONE`;
      2. zero `%REVIEW_TERMINAL` members → `ROUND_EVIDENCE_FREE` (this includes the
         roster-present-zero-sections case);
      3. every lens passes the full test **and** `_has_deferred_code_review` is false →
         `ROUND_COMPLETE`;
      4. otherwise → `ROUND_PARTIAL`.
- [ ] **State the boundary in a comment beside rule 2**: one terminal lens among four
      `capture-absent` is `ROUND_PARTIAL` and closes. That is the requirement's scope
      (`b-` FR1 — a round that produced *no* evidence, not one that produced *poor*
      evidence), not an oversight for a later reader to "fix".
- [ ] Rewrite `review_complete` as `_judge_round(...) eq ROUND_COMPLETE`. Signature, croak
      and POD contract unchanged; POD points at the new sub for the taxonomy.
- [ ] Add `review_round_state` as the exported wrapper. **Its callers are the marker helper
      and the tests** — one in-tree production callsite. Recorded here so the single-callsite
      heuristic reads as considered: the taxonomy is the module's published interface and
      `closure_refusal` is the gate's answer, not a substitute for it.

**Ordering note that is easy to get wrong**: `_has_deferred_code_review` currently
short-circuits the whole function. It must now bar only `ROUND_COMPLETE` (rule 3), so a
deferred round with non-terminal lenses still reaches `ROUND_EVIDENCE_FREE` and gates.

### Step 3: `CWF::TaskState` — the marker
- [ ] `_marker_digest(\@lines)` — the **first 12 lowercase hex** of a SHA-256 over the wf
      file's lines **with the `- **Off-record evidence**:` line removed** (so the marker never
      hashes itself). `Digest::SHA` is core. This is a *binding* digest, not integrity
      verification, so the implementation-diversity argument for `sha256sum` does not apply.
      **Why the file and not the lens states**: the states digest is constant across
      evidence-free rounds of a fixed roster, which is the only case it is ever consulted in.
      The file changes between rounds; the states need not. Stated cost: any edit to the wf
      file between marking and closing invalidates the marker and it must be re-recorded.
      That is friction in the safe direction, and it makes the marker effectively single-use.
- [ ] `off_record_evidence_get(\@lines)` → `($value, $why)`, modelled line-for-line on
      `reviewers_launched_get`: one fence-aware `_task_reference_key_scan`. Absent → a bare
      `return;` (which yields `()` in list context and `undef` in scalar, avoiding the
      `(undef)`-is-true trap). Sited outside the section → `<outside Task Reference>`; empty
      → `<empty>`; failing the anchored shape test `/\A[0-9a-f]{12} \S/` → `<malformed>`.
      `$why` is a **class**, never the text. **POD states list-context only.**
- [ ] `off_record_evidence_set($file_path, $digest, $reason)` → `_task_reference_set`, with
      the **caller-side** guard `_task_reference_set` documents as not providing. `croak`
      (whole call, never sanitise) when `$reason`:
      - contains any C0 control character, `\x{2028}` or `\x{2029}` — one anchored regex,
        which covers the `\n`/`\r` line-forging case and the ANSI-escape variants in the same
        stroke;
      - matches `/\A- \*\*/`;
      - has no non-whitespace character (an empty reason is a valid, matching marker that
        records no accountability at all — the one field making the exemption auditable);
      - exceeds 200 characters.
- [ ] Comment the guard with the reason: a newline lets a reason forge
      `- **Review Anchor**: <sha>` in one call, which advances the anchor past unreviewed
      content, is invisible, and is unreachable by any read-side check because the injected
      line is not the marker line.

### Step 4: `CWF::TaskState` — the composed answer
- [ ] `closure_refusal($file_path, $phase_letter)` — **two arguments, no `$repo_root`.**
      Returns `undef` or one of the four `REFUSAL_*` constants.
      The refusal decision is root-independent by construction: `ROUND_EVIDENCE_FREE` is
      judged on bare membership, and the fence, roster and marker classes do not consult a
      root either; `ROUND_COMPLETE` and `ROUND_PARTIAL` both return `undef`. It passes
      `undef` to `_judge_round` internally. `review_round_state` and `review_complete` keep
      their three-argument form. **One POD line records why the signature differs from its
      siblings** — the alternative is a parameter every caller must compute, one caller
      cannot compute cheaply, and no caller can influence.
- [ ] Mapping: `ROUND_UNDECIDABLE` → the fence or roster class, from the same read.
      `ROUND_EVIDENCE_FREE` → read the marker from the **same** `@lines`: absent →
      `REFUSAL_EVIDENCE_FREE`; a `$why`, or a digest ≠ `_marker_digest(\@lines)` →
      `REFUSAL_MARKER_UNUSABLE`; matching → `undef`. Anything else → `undef`.
- [ ] One read of the file feeds the round walk, the marker read **and** the digest. Two
      reads is the defect this design exists not to introduce.

### Step 4b: `CWF::TaskState` — the strictness knob (D9)

**Amended after `d-` first closed, following an owner-directed scope addition and a five-lens
re-review of `c-`. This step was not itself re-reviewed; `c-` D9 was, and this step only
places what D9 decided.**

- [ ] Add `REFUSAL_CONFIGURED_STATE` to the `use constant` block — **five** refusal classes
      now, not four. Both scripts' message tables gain a row (Step 6).
- [ ] `_refuse_on_states()` — **the one read** of `workflow.closure.refuse-on-states` (note the
      namespace: `workflow.`, beside `status-values`, **not** `security.review.`, which
      belongs to `security-review-changeset`). Returns a validated arrayref; caches the
      derived list once, as `_ensure_status_map` does — `load_config` caches the document but
      not the validation, and this is called per closure.
- [ ] Validation and degrade: entries lower-cased and trimmed; vocabulary is `findings`,
      `error`, `capture-absent`, `deferred` (**`no findings` is rejected**; `capture-absent`
      is **accepted** — it is not the floor, and barring it would leave a four-clean-plus-one-
      absent round unconfigurable). `carp` not `warn`: the module already imports
      it and uses it for the roster diagnostic, and `warn` blames the module rather than the
      caller holding the bad config.
- [ ] **Degrade per entry, not wholesale** — *corrected during `f-`; three reviewers reached
      this independently.* This step first said "non-array, non-string entry, or unknown
      token → `carp` naming the key only, degrade to `[]`". Applying that to a bad **entry**
      is fail-open on a security gate's configuration in the most likely operator error
      there is: `["findings", "not-a-state"]` silently stops refusing on `findings` too,
      leaving a project that has configured strictness quietly back at the floor. Drop the
      bad entry, keep the rest — strictly stricter, and free. A **structural** fault (a
      non-array value) still degrades whole, because there are no entries to keep.
- [ ] The diagnostic names the key and the entry's **index**, never its value. The index
      leaks nothing and is the difference between an operator who can fix a four-entry list
      and one who must bisect it; the value is precisely the text that failed validation,
      which is the one class the echo rule excludes (see Step 6).
- [ ] **The silent-degrade case must warn.** `load_config` wraps `decode_json` in a bare
      `eval` and returns `undef`, so an unparseable `cwf-project.json` produces no config and
      no diagnostic. `carp` (key only) when `load_config` returns `undef` **while a
      `cwf-project.json` exists on one of its search paths**. Do not claim the degrade is
      loud without this.
- [ ] **The single extraction.** `_judge_round` splits each recorded state **once**, inside
      the walk it already performs, and returns each lens's **whole** value *and* its bare
      token. Do **not** add a second parser in `closure_refusal`.
      **The rule is not a colon split** — that was corrected against the corpus: 446 bare
      `findings`, 288 `no findings`, 33 `error`, 15 `deferred`, and every qualified line uses
      an em-dash, period, comma, arrow or parenthesis, **zero** colon-qualified. Match is:
      the lower-cased state **equals** a listed token, or **begins with it followed by a
      non-alphanumeric**. `findings` must not match `no findings`.
- [ ] **`%REVIEW_TERMINAL` is untouched** — still an exact lookup on the whole value.
      Loosening *that* match is what `plan-review.md` forbids, because it would make
      `no findings: <any reason>` terminal for every lens in every phase.
- [ ] `deferred` needs its **second clause**: it is never a lens state (both exec SKILLs write
      it under `## Changeset Review — Code (Deferred)`, a heading that does not end in
      `" Review"`), so a listed `deferred` matches `_has_deferred_code_review`, not a recorded
      state. Without this the token is dead and the over-cap case — the one an operator means
      — still closes.

### Step 4c: `closure_refusal` — the knob branch (D9)

- [ ] Match over the **recorded states of every lens in the union denominator**, never the
      roster. A roster-scoped test would make a deleted `- **Reviewers launched**:` line a
      silent off switch: an absent roster returns `([], undef)`, the normal non-diagnostic
      state, so nothing else fires. A lens with no recorded state is reached only by the floor.
- [ ] Order: floor first (`evidence-free`, `undecidable`), then the knob. The marker is
      consulted **only** on the `evidence-free` branch — a `configured-state` refusal is
      **not markable**, or the owner's own configured strictness becomes clearable by the D7
      self-certification residual.

### Step 5: `CWF::WorkflowFiles`
- [ ] `phase_letter_of($name)` → `'a'..'j'` or `undef`, beside `phase_stem_of`, same optional
      `.md`, added to `@EXPORT_OK`, derived from the same pattern rather than a second regex.

### Step 6: The two enforcement points
- [ ] `cwf-checkpoint-commit`: after `$wf_file` is resolved and **before** `status_set`, call
      `closure_refusal($wf_file, $letter)` — the letter is already validated from `@ARGV`, so
      do not re-derive it from the filename. No `find_git_root()` call is added; the existing
      one at the anchor path stays where it is.
- [ ] `cwf-set-status`: gate only when **all three** hold — `status_is_terminal($new)`,
      `phase_letter_of(basename($file))` yields a letter, **and** the target resolves inside a
      task directory (the same resolution `cwf-checkpoint-commit` performs). The containment
      test is not optional: `status_set` is confined by file *content*, not path, so without
      it any file anywhere named `b-*.md`/`f-*.md` carrying a `**Status**:` line would be
      judged and could be refused — a new failure on a path that works today. Failing any of
      the three → pass through unjudged, exactly as today. `cwf-set-status` gains **no**
      `CWF::Common` import and **no** subprocess.
- [ ] **Both call sites wrap the call the same way**: `eval { $class = closure_refusal(…); 1 }
      or do { … }`, per `cwf-record-reviewers`' comment on why `if ($@)` misses. A **thrown**
      error refuses — fail closed — with its own message and `exit 4`, so no uncaught croak
      emits an undocumented message and exit code on the enforcement path.
- [ ] Both diagnostics per [Diagnostic catalogue](c-design-plan.md#diagnostic-catalogue),
      keyed off the **five** `REFUSAL_*` constants (not literals) in each script, each
      `<prog>:`-prefixed.
- [ ] **What may and may not be echoed** (D9): never a marker's reason, never a lens's
      recorded qualifier — both are model-written. **Always** the configured token and its
      key — not because the config is "owner-written" (`cwf-project.json` is unhashed and
      unprotected, so that is an assumption nothing verifies) but because the token is a
      **validated member of a closed vocabulary** and the key is a compile-time literal.
      *Corrected during `f-`.* The rule generalises as: echo config text only after it has
      passed validation against a closed set; otherwise name it by class or position, as
      the roster diagnostic and the degrade `carp`s do. The `configured-state` message names the lens, the
      token and `workflow.closure.refuse-on-states`, and offers the remedy that exists — act
      on the state, or change the setting. It must **not** point at
      `cwf-mark-off-record-evidence`, which refuses non-evidence-free rounds.

### Step 7: The marker helper
- [ ] `.cwf/scripts/command-helpers/cwf-mark-off-record-evidence`, copying
      `cwf-record-reviewers`' shape exactly.
- [ ] Resolve the repo root here — **this is the one place it is worth a subprocess**, because
      telling `ROUND_PARTIAL` from `ROUND_COMPLETE` in the refusal message needs corroboration.
- [ ] Refuse (exit 1) unless `review_round_state` is `ROUND_EVIDENCE_FREE`, and **name the
      state in the message**: `refusing — the round for <phase> is <state>; a marker may only
      be recorded on an evidence-free round`. That message is the consumer for `ROUND_PARTIAL`
      and `ROUND_NONE`, which otherwise have no reader, and it is where an owner actually
      meets the distinction.
- [ ] State in the POD that this check prevents pre-planting on a healthy phase and **only**
      that: it cannot remove a marker already written.
- [ ] Compute `_marker_digest` from the same lines and call `off_record_evidence_set`. Print
      both outcomes distinctly (`recorded` / `already recorded`) and **neither message echoes
      the reason** — its own argument or an existing line's. The POD says so.
- [ ] `chmod 0500` to match the recorded ceiling.

### Step 8: Documentation
- [ ] `checkpoint-commit.md`: the normative statement — what an evidence-free round is, that
      closure is refused, that the agent **stops and asks** rather than self-certifying, the
      anti-rationalisation sentence verbatim, the marker's meaning, that a marker is bound to
      the file as it stood so an edit invalidates it, and that a *stale* marker is inert.
- [ ] `checkpoint-commit.md` § "Manual Procedure (reference)" step 1 → `cwf-set-status`
      (already allowlisted, so it raises no prompt).
- [ ] `security-review.md` and `plan-review.md`: one citation each, each carrying a gist.
- [ ] `glossary.md`: **off-record evidence marker**, cross-referenced from `acknowledgement`
      so the two are told apart at the point of confusion.
- [ ] **D9 doc work.** `checkpoint-commit.md` also documents the **key** —
      `workflow.closure.refuse-on-states`, its vocabulary, its `[]` default and its
      union-not-replace rule for any future tier — because it owns closure and no `workflow.*`
      key has a reference home today. A config-key reference is not a second copy of the rule,
      so this does not breach D6.
- [ ] **D9**: add the key to `CWF-PROJECT-SPEC.md`'s `cwf-project.json` shape reference. The
      template needs **no** change under the `[]` default (the `max-lines` precedent, which
      `t/cwf-project-template.t` already asserts).
- [ ] **D9**: both exec SKILLs carry *"Do NOT block on `findings` from either reviewer"*,
      which a configured knob makes conditionally false. Add a clause naming the knob to each.
      **Neither SKILL is in `script-hashes.json`** — verified — so these two edits fire no
      sha256 mismatch and need no manifest step here.

      *Wording corrected during `f-`.* This read "Do not add one", which invites a later
      reader to cite it as evidence the question was examined and closed. The accurate
      statement is narrower: **no manifest step is possible today, because the entire
      `.claude/skills` / `.cwf-skills` class is unregistered** — zero entries in
      `script-hashes.json` and zero in `install-manifest.json`. That is a class-wide gap,
      not a judgement that these two files need no coverage, and it is pointed: this same
      task registers `checkpoint-commit.md` as a new 0444 entry because it carries the
      gate's normative contract, while the two files that tell an agent to honour that
      contract carry none. Recorded on the BACKLOG; still out of scope here.

### Step 9: Registration and validation
- [ ] `cwf-manage validate` after every hashed-file edit; permission drift is fix-on-sight.
- [ ] Update `script-hashes.json` through the documented hash-update path. Editing
      `security-review.md`, `plan-review.md` and `glossary.md` **will** fire sha256
      mismatches: expected, because this task authored the change, and resolved by the
      documented per-entry path — never smoothed, never a blanket recompute.
- [ ] **No `.claude/settings.json` edit.** The allowlist entry is derived from the manifest by
      `cwf-claude-settings-merge`; the owner runs it, after the helper exists on disk.

## Code Changes

The one non-obvious shape — the classification order, where getting the sequence wrong
inverts the gate:

### Before
```perl
return 0 if _has_deferred_code_review(\@lines);        # decisive over everything
my ($shape, $states) = _collect_review_states(\@lines);
return 0 unless $shape;
...
for my $lens (sort keys %want) {
    return 0 unless $rec && defined $rec->{state};     # early return: cannot count
    return 0 unless $REVIEW_TERMINAL{ $rec->{state} };
    ...
}
return 1;
```

### After
```perl
# guards 1-5 first, each returning ROUND_UNDECIDABLE (or croaking)
my $launched = $roster_usable_and_present
            || grep { defined $states->{$_}{state} } keys %$states;
return ROUND_NONE unless $launched;                   # covers a/e/h/i/j, and stray prose

my ($seen, $members, $full) = (0, 0, 0);              # tally, no early return
for my $lens (sort keys %want) {
    $seen++;
    my $rec = $states->{$lens} or next;
    next unless defined $rec->{state};
    $members++ if $REVIEW_TERMINAL{ $rec->{state} };  # membership ONLY
    $full++    if _lens_corroborated($shape, $rec, $repo_root);
}
return ROUND_EVIDENCE_FREE if $members == 0;          # one terminal lens => PARTIAL, by design
return ROUND_COMPLETE      if $full == $seen && !_has_deferred_code_review(\@lines);
return ROUND_PARTIAL;
```

Illustrative, not literal. It is here because the *order* is the correctness argument:
the five guards run first, the launch test before the tally, `evidence-free` before
`complete`, membership-only for the former and corroboration for the latter, and `deferred`
barring only `complete`.

## Test Coverage
**See e-testing-plan.md for complete test plan**

Landing sites, so `e-` places rather than invents:
- `t/checkpoint-anchor.t` — the round taxonomy, `review_complete` non-regression (including
  the dangling-`Report:` cases that separate the two terminality notions), the existing
  empty-lens-set guard, and the Step 1 regression case in the existing end-to-end harness.
- `t/cwf-set-status.t` — the terminal-transition gate, and the three pass-through conditions.
- `t/closure-gate.t` (new) — the four refusal classes, marker validation and digest binding,
  the pre-write proof, and the no-false-refusal matrix.

**No `%PHASE_BEARS_REVIEW` drift test**: the constant is not built (see Goal). The
recorded-launch test is exercised directly instead, which is assertable against behaviour
rather than against itself.

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

Two that bind this phase specifically:
- the Step 1 case **failed** before Step 2 and passes after — the observed failure output is
  recorded, not asserted from memory;
- `prove -r t/` is green overall, with any pre-existing failure attributed by evidence rather
  than by rewording the bar.

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

**Nothing here is owner-gated.** The earlier draft carried a `.claude/settings.json` edit as
owner-gated work; that edit does not exist — the entry is derived from the manifest. The only
owner action left is running `cwf-claude-settings-merge` at their convenience, which affects
whether the marker helper prompts for permission, not whether the gate works.

## Plan Review — implementation

Plan revision reviewed: `ef66c497715e094aaa8461c89c4f416cb4ebdd5d`
Run key: `ef66c497715e`

Mechanical check (`plan-mechanical-check --plan-type=implementation`): 1 finding,
`path-advisory` on `.cwf/scripts/command-helpers/cwf-mark-off-record-evidence`. **Adjudicated
as expected** — that is the helper this task creates, not a typo. No action.

### Security Review

**State**: findings

Summary: The round digest that is meant to stop a marker becoming a standing exemption is constant for the only case it is consulted in — an evidence-free round is by definition all-non-terminal, so a fixed roster of `capture-absent` lenses yields the same digest every round and a round-1 marker silently opens the gate for every later round; its input is also under-specified (qualified state text, missing-section lenses), and the "never print the reason" prohibition is not extended to the writing helper's own output.

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/implementation/ef66c497715e/security.md`

### Best-Practice Review

**State**: findings

Summary: the four refusal classes ship as bare literals duplicated across two enforcement scripts, the interface hazard the ROUND_* constants were added to remove; Step 6 specifies no behaviour for a thrown closure_refusal, so an uncaught croak emits an undocumented message and exit code on the gate path; off_record_evidence_get's absent-case and scalar-context contract is left ambiguous and the digest length is unpinned across three agreeing sites

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/implementation/ef66c497715e/best-practice.md`

### Improvements Review

**State**: findings

Summary: a hand-maintained review-bearing-phase constant plus an unbuildable drift test can be replaced by the requirement's own "did this phase record a launch" test, which also removes a conflict with the no-review-states carve-out; and the repo-root argument threaded into both gate call sites cannot affect the refusal but adds a git subprocess to a helper required to spawn none

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/implementation/ef66c497715e/improvements.md`

### Robustness Review

**State**: findings

Summary: _judge_round assigns no token to an empty/unreadable file (the gate's answer for "no evidence readable" is left to the keyboard); classification rule 1's `&& !$shape` conjunct turns stray review-shaped prose in a/e/h/i/j into a false closure refusal; Step 2's preserved-guard list drops `return 0 unless @$expected`, which the new tally does not subsume and whose existing test (TC-A6, phase h) stops covering it; cwf-set-status's over-breadth is unresolved (prior design finding 6 applied only in half) so any [a-j]-named file with a Status line is now judged and can be refused, and Step 6 omits its $repo_root; the round digest binds states not the run, so a re-run with identical capture-absent states replays the old marker; the marker's digest length and anchored shape test are unspecified; the write guard accepts an empty reason.

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/implementation/ef66c497715e/robustness.md`

### Misalignment Review

**State**: findings

Summary: The plan hand-authors a .claude/settings.json allowlist entry that cwf-claude-settings-merge already derives from script-hashes.json, leaves the glossary.md hash update conditional on a fact the manifest settles, drops review_round_state to a single callsite against the dead-code plan-time heuristic, and lands a %PHASE_BEARS_REVIEW drift test with no oracle to compare against

Report: `implementation-guide/267-bugfix-gate-phase-closure-on-all-absent-review-round/plan-reviews/implementation/ef66c497715e/misalignment.md`

**Two `c-` decisions were superseded by this round** and are recorded in the Goal section
above rather than left as a contradiction between the two files: `%PHASE_BEARS_REVIEW` is not
built, and the round digest binds the wf file rather than the lens states.

**Two reports fired the harness injection detector** (class `settings-json`, security and
misalignment). Both preserved files carry a header notice naming the passage that fired and
the evidence that it was benign; the preserved bytes are the pre-neutralisation reports.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All nine planned steps executed in order, with no step skipped and nothing deferred. Steps 4b
and 4c (the D9 strictness knob) were added to the plan by amendment after the decision landed
mid-design, rather than being carried as unplanned work in `f-`.

Two deviations from the plan as written, both corrections rather than changes of approach:

- **`_state_matches` is not a colon split.** The plan assumed states might be
  colon-qualified. The corpus is 446 bare `findings`, 288 `no findings`, 33 `error`, 15
  `deferred` and **zero** colon-qualified, so the rule matches the bare token or a token
  followed by a non-alphanumeric.
- **`_refuse_on_states` degrades per entry, not per list.** A single bad entry in the
  configured list now carps and is ignored, leaving the rest of the list live. Three
  reviewers converged on this independently; the original plan discarded the whole list.

## Lessons Learned
**Editing hash-tracked files costs four test failures until the Step 9 refresh.** Four test
files failed during execution purely on sha256 manifest drift. This is the plan working as
designed — the refresh is a planned step, not a fix — but a plan touching several `.cwf/`
scripts should say so explicitly, so the failures read as expected rather than as defects.

**Plan an assertion against the shape you checked, not the shape you remember.** Three test
bugs (TC-20, TC-35, TC-51) were all assertions written from recollection: one joined fixture
lines instead of the values under test, one matched backticks in comments and POD, one
matched a message string a later refinement had changed.
