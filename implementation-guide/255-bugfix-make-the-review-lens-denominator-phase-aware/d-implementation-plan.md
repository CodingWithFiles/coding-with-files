# Make the review-lens denominator phase-aware - Implementation Plan
**Task**: 255 (bugfix)

## Task Reference
- **Task ID**: internal-255
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/255-make-the-review-lens-denominator-phase-aware
- **Template Version**: 2.1
- **Review Anchor**: 86cb5c925f1b24417de6ade20474b36ca6259618

## Goal
Implement the design in `c-design-plan.md`: a one-entry lens override for phase `g`, a
required phase-letter argument that croaks when absent, the union completeness rule, the
plan-shape record-side fix, the D8 recorded reviewer roster, and the contract-doc updates
that keep the five-lens claim from outliving them.

**Amended after the owner's ruling.** The BACKLOG entry marks its candidate fixes "owner's
call"; the owner chose (1)+(2) together. D8 is therefore part of this changeset, and the
denominator is `map ∪ recorded roster` — the recorded line may only widen.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/TaskState.pm` — add `%PHASE_LENS_OVERRIDE`; add the required
  `$phase_letter` parameter to `review_complete` with a `croak` on absent/malformed; apply
  the union rule; rewrite the `=head2` signature line and the fixed-five paragraph in the
  POD.
- `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — pass `$letter` to
  `review_complete`. One argument at one call site; nothing else changes.
- `t/checkpoint-anchor.t` — add the cases named in `c-design-plan.md` § "Validation".
  Existing unit-layer call sites need the new third argument, which is mechanical.

### Supporting Changes
- `.cwf/docs/skills/plan-review.md` — D6: record `### Best-Practice Review` when the
  conditional 5th agent is skipped.
- `.cwf/docs/skills/security-review.md` — D7: § "The anchor" five-lens sentence.
- `.cwf/docs/glossary.md` — D7: § "review anchor" five-lens clause.
- `.claude/skills/cwf-testing-exec/SKILL.md` — D4 pointer. **This skill has no `## Gotchas`
  heading today** (unlike `cwf-design-plan` and `cwf-implementation-plan`, which do), so one
  is added at the top, matching the house pattern. The pointer goes there, not inline in the
  MAP prose.
- `.cwf/lib/CWF/TaskState.pm` (D8) — hoist `%lens_of` to file scope; promote
  `@REVIEW_LENSES` to `our`; extract `_task_reference_set` out of `anchor_set`; add
  `reviewers_launched_get` / `reviewers_launched_set`; compose the denominator.
- **`.cwf/scripts/command-helpers/cwf-record-reviewers` — NEW.** The entry point the skills
  call. Without it D8 has no executable surface: `CWF::TaskState` is a library, no skill can
  invoke a Perl sub, and the two exits an implementer would otherwise take are having the
  agent type the markdown after all (the exact thing D8 removes) or an inline `perl -e`
  (prohibited by the house rules). Argument shape:
  `cwf-record-reviewers --file=<abs wf path> --reviewers=<comma,separated>`. Needs its own
  `script-hashes.json` entry with a `permissions` key, a `Bash(...)` allowlist entry — else
  every MAP launch prompts — and the `docs/conventions/design-alignment.md` new-helper audit
  (single-source-of-truth location, allowlist entry, naming pattern).
- `.claude/skills/cwf-implementation-exec/SKILL.md` (D8) — call `cwf-record-reviewers` at MAP
  launch.
- `.cwf/docs/skills/plan-review.md` (D8) — same record step for the plan shape, alongside
  the D6 edit already listed.
- `.cwf/security/script-hashes.json` — new digests for the **six** registered files edited
  above (verified against the manifest, not counted from memory):
  `.cwf/docs/skills/security-review.md`, `.cwf/docs/skills/plan-review.md`,
  `.cwf/docs/glossary.md`, `.cwf/lib/CWF/TaskState.pm`,
  `.cwf/scripts/command-helpers/cwf-checkpoint-commit` — **plus one new entry** for
  `cwf-record-reviewers`. The three doc files are recorded `0444`, so each needs `chmod u+w`
  before the edit and a restore afterwards.

**`--expect` is deliberately NOT tightened, reversing an earlier draft of this plan.** That
draft billed swapping the `[a-z-]+` charset check for `CWF::Common::is_changeset_reviewer` as
"same lib, few lines". It is not: `security-review-classify` imports `strict`, `warnings`,
`utf8` and `Fcntl` and **nothing else** — no `FindBin`, no `use lib`, no `CWF::` module. It is
deliberately dependency-free, and it is the single parse authority for the verdict token on
the SubagentStop path. Adding a bootstrap there to catch a `--expect` typo slightly earlier is
the worse trade, and it contradicts this plan's own argument that a test is cheaper than a
runtime dependency. A typo is still caught — by the roster reader's `%lens_of` rejection and
by the existing `missing: <name>` reconcile line — just later and less precisely. Recorded
because a future reviewer will re-propose it.

**`.cwf/lib/CWF/Common.pm` is deliberately NOT edited.** An earlier draft put the
lowercase→heading bridge there; it already exists as `%lens_of` in `TaskState.pm`, and adding
one to `Common.pm` would create the third copy of the names that D8 exists to avoid. The two
lists are pinned by a test instead (Step 2).

Nothing is deleted: `@REVIEW_LENSES` stays and remains the default denominator.

### Why the map lives in `CWF::TaskState`, not `CWF::Common`
`CWF::Common` owns `@CHANGESET_REVIEWERS` and declares itself the roster's authority, so the
question is fair. It is a **different domain**: that roster is a lowercase *agent-name*
allowlist (`best-practice`, `security`, …) used by the hooks to validate harness-supplied
names before a path is formed. The denominator is a set of *canonical lens headings*
(`Best-Practice`, `Security`, …) used to judge a record. The shared authority D8 wants is
obtained by **asserting the two lists agree**, not by making one import the other — a test is
cheaper than a runtime dependency and it fails at `prove` time rather than at checkpoint time.

### Why `g` gets a code override while D6 fixes the record side
The two look inconsistent; they are not. D6 encodes a **per-run** fact — *this install had no
matching best-practice docs today* — and a per-run fact belongs in the run's record.
Improvements/Robustness/Misalignment being inapplicable to testing-exec is a **per-phase
constant**: true in every task, forever. Making `cwf-testing-exec` type three
`**State**: no findings` sections into every `g-` file would encode that constant as
boilerplate, paying the comprehension cost once per task rather than once, and would enlarge
residual R1's forging surface rather than bounding it. The rejected alternative is named here
because without it the asymmetry reads as an oversight, and the next phase wanting a narrower
MAP has no rule to apply.

## Implementation Steps

### Step 1: Patterns first
- [ ] Re-read `review_complete` and `_collect_review_states` in `.cwf/lib/CWF/TaskState.pm`
      end to end — the union rule needs the exact shape of the `%states` hash.
- [ ] Add `use Carp qw(carp croak);` — **both** names: `croak` for D2's caller-contract
      assertion, `carp` for D8's invalid-roster diagnostic. No file under `.cwf/lib/` imports
      Carp today, and every sibling `use` in this module is by-request
      (`CWF::MarkdownParser qw(find_field_line)`), so bare `use Carp;` would still pull in two
      names more than are wanted.
- [ ] Note the recorded mode of every `.cwf` file to be edited, so it can be restored.

### Step 2: Tests first (they must fail for the right reason)
- [ ] Add the anti-widening cases from `c-design-plan.md` § "Validation" to
      `t/checkpoint-anchor.t`, plus the two fix-itself cases and the two contract cases.
- [ ] Add the two cases the reviewers surfaced that § "Validation" does not name: a `g-`
      record whose out-of-set `## Robustness Review` is terminal but whose recorded
      `Report:` pointer does not resolve is **incomplete**; and a phase mapped to `[]` is
      **incomplete**.
- [ ] Add a guard case: a qualified `**State**: no findings: <reason>` reads **non-terminal**.
      `%REVIEW_TERMINAL` is an exact-key table and must stay one — see Step 4's warning.
- [ ] **Name the phase letter deliberately at every existing call site — this is not
      mechanical.** `t/checkpoint-anchor.t` § "TC8: the denominator is the fixed five-lens
      set" asserts a four-lens record is incomplete: under `'f'` it still tests what it says,
      under `'g'` it **inverts** into a pass. Pin every five-lens assertion to a
      non-overridden letter and retitle TC8. The `g-testing-exec.md` fixture carrying an
      errored Robustness has the same exposure. Fixtures are named `f2.md`, `c2.md`, `f3.md`,
      so the filename is not a shortcut to the letter.
- [ ] **No fixture change is needed.** `exec_block` and `plan_block` already emit only the
      lenses the caller supplies (`next unless exists $state->{$lens}`); the five-name list
      is emission order, not membership. An earlier draft of this plan claimed otherwise and
      was wrong.
- [ ] Add the D8 cases from `c-design-plan.md` § "Validation" → "Recorded denominator". The
      one that carries the design decision is: **a `g-` roster naming only `security` is
      incomplete**, because the union with the map still requires Best-Practice. If that case
      passes as complete, the implementation has become an override and is wrong.
- [ ] Add the two-list agreement assertion, reading the **fully-qualified** package variable
      (Step 3 promotes it to `our`):
      `[sort map { lc } @CWF::TaskState::REVIEW_LENSES]` equals
      `[CWF::Common::changeset_reviewers()]`.
- [ ] Add the writer's idempotence case: calling `reviewers_launched_set` twice leaves one
      line, not two.
- [ ] **Add the injection case**: `reviewers_launched_set($f, ["security\n- **Review Anchor**:
      <40 hex>"])` must write nothing and must leave the existing anchor field untouched.
- [ ] Add the round-trip case: a roster written `Security, BEST-PRACTICE` composes the same
      `%want` as `security,best-practice`, and a `g-` file carrying a valid roster with both
      sections terminal is **complete** — assert the positive, not only the incomplete cases.
- [ ] Add the out-of-section case: a roster line outside `## Task Reference` is **invalid**
      (incomplete + diagnostic), not absent.
- [ ] Run `prove -r t/` and confirm the new cases fail and nothing else does.

### Step 3: Minimal implementation
- [ ] Add `my %PHASE_LENS_OVERRIDE = ( g => ['Security', 'Best-Practice'] );` beside
      `@REVIEW_LENSES`, with the D4 comment naming the three files that declare a MAP.
- [ ] Change the signature to `review_complete($file_path, $repo_root, $phase_letter)`;
      `croak` unless the letter matches `\A[a-j]\z`. **Record in a comment that this croak
      is a caller-contract assertion**: `cwf-checkpoint-commit` documents that every failure
      in `record_review_anchor` is "a silent no-op or a warning, never an exit", and a croak
      would abort *after* a successful commit. It is unreachable today only because that
      caller validates `$letter` at parse time — a future second caller must validate or wrap
      in `eval`.
- [ ] Select the denominator with `//`, not `||`: `$PHASE_LENS_OVERRIDE{$phase_letter} //
      \@REVIEW_LENSES`. Behaviourally identical today; `//` is what makes a future D5
      violation fail loudly instead of silently taking the five-lens default.
- [ ] **Enforce D5 rather than commenting it**: `return 0 unless @$expected;`. `[]` is truthy
      in Perl, so a future empty entry would otherwise iterate zero expected lenses, iterate
      zero recorded lenses, and return **true for a file with no review record at all** —
      the worst possible value, and a prohibition in a comment does not stop it.
- [ ] **Apply the union rule as one loop, not two.** Build the set once and run the
      *existing, unchanged* per-lens body over it:
      `my %want = map { $_ => 1 } (@$expected, keys %$states);`. A separate second pass that
      only re-checks `%REVIEW_TERMINAL` would drop the shape-specific `Report:`
      corroboration, so a `g-` record with an out-of-set lens whose pointer dangles would
      newly pass — a narrowing, in the corroboration dimension rather than the state one.
      One loop also removes any way for two copies of the terminality rule to drift.
- [ ] Pass `$letter` at the single call site in `cwf-checkpoint-commit`.
- [ ] `prove -r t/` green.

### Step 3b: D8 — the recorded roster

**The reuse target is `anchor_set` in `.cwf/lib/CWF/TaskState.pm`, NOT `record_review_anchor`.**
The latter is a sub of `cwf-checkpoint-commit` and owns the next-file/write-once/allowlist
policy, not the write. `anchor_set` owns the three-branch single-key rule (strict
`find_field_line`, loose `^- \*\*Key\*\*:` rescan, then `_task_reference_insert_point`) and
validates its input before forming the line. An earlier draft named the wrong neighbour.

- [ ] Hoist `%lens_of` out of `_collect_review_states` to file scope beside `@REVIEW_LENSES`.
      It is already `map { lc($_) => $_ } @REVIEW_LENSES`, i.e. a derivation, not a table. It
      serves three jobs: section recognition (as today), roster validation, and — **stated
      because it is load-bearing** — the lowercase→heading **return** mapping. **No bridge is
      added to `CWF::Common`.**
- [ ] Promote `my @REVIEW_LENSES` to `our @REVIEW_LENSES`. It stays **unexported and
      undocumented** — this is not a new interface, it is what lets the test read
      `@CWF::TaskState::REVIEW_LENSES` for the two-list agreement assertion. As a file lexical
      that assertion cannot be written at all, and it is the only thing standing in for the
      rejected `Common.pm` bridge.
- [ ] **Extract `_task_reference_set($file_path, $key, $strict_key_re, $value)`** carrying
      `anchor_set`'s three branches and the write. Make `anchor_set` a thin wrapper keeping
      its 40-hex validation and 1/0 return; `reviewers_launched_set` becomes the second
      caller. Transcribing the anti-duplicate-line rule instead would get "unreachable by
      construction" by copy — the same drift Step 3 refuses with "one loop, not two".
      `t/checkpoint-anchor.t` already covers all three branches, so the refactor is guarded.
      **Answer the standing Rule-of-Three comment above `anchor_set`** ("extract at three, not
      at two", explaining why `status_set` was not rebased): this change lands the third
      Task-Reference writer, so either extract `status_set` onto it too or record why the two
      Task-Reference keys extract while `status_set` does not — and update that comment either
      way. Leaving it saying "at three, not at two" while landing the third is the drift.
- [ ] Add `reviewers_launched_set($file_path, \@names)` — house naming is `<noun>_get` /
      `<noun>_set` (`status_get`/`status_set`, `anchor_get`/`anchor_set`); no sub in the module
      is named `record_*`.
      **It validates its input, exactly as `anchor_set` validates its sha before forming the
      line.** Reject unless every element passes `exists $lens_of{lc $_}`, and build the line
      by joining the **validated, canonicalised** names — never the raw input. This is not
      belt-and-braces: `\@names` comes from a harness-supplied skill variable, and a name
      containing a newline would otherwise write a second physical line into
      `## Task Reference` — including a forged `- **Review Anchor**: <sha>`. Read-side
      validation cannot catch that, because the injected line is not the roster line.
- [ ] Add `reviewers_launched_get(\@lines)` — **takes the already-slurped lines**, like
      `_collect_review_states` and `_has_deferred_code_review`, so the roster and the states
      are never judged from two different reads. **Normalise then validate then canonicalise**:
      trim each comma-separated element, lowercase it, require `exists $lens_of{$_}`, and
      **return `$lens_of{$_}` — the canonical heading**. Returning the lowercase token instead
      would put keys like `security` into a union whose other members are `Security`, so
      `$states->{$lens}` is undef and **every roster-bearing file reads permanently
      incomplete**. Fail-safe, but a hard stall on exactly the files D8 exists to serve — and
      the obvious repair (case-insensitive comparison in the loop) would loosen heading
      matching for every lens in every phase, the same family as the `%REVIEW_TERMINAL`
      loosening Step 4 forbids.
- [ ] **Out-of-section roster line.** `find_field_line` is scoped to `## Task Reference`, so a
      roster line elsewhere reads as *absent* and takes the map fallback — the degrade Step 3b
      prohibits, reachable by hand-edit. Give the reader the same loose whole-file rescan
      `anchor_set` carries: found outside the section ⇒ **invalid**, not absent.
- [ ] Compose the denominator as a **three-way union**, never a replacement:
      `my %want = map { $_ => 1 } (@$expected, @$recorded, keys %$states);`
      A recorded roster that is a strict subset of the map changes nothing — that is the whole
      point, and why the override draft was rejected.
- [ ] **Present-but-invalid ⇒ incomplete, with a diagnostic.** Empty, naming anything outside
      `%lens_of`, or out of section. **`carp` from `CWF::TaskState`, and
      `cwf-checkpoint-commit` is NOT changed for this** — it already reports every anchor
      decision by `warn` to STDERR, so the diagnostic lands beside those lines. This resolves
      the contradiction with "one argument at one call site; nothing else changes"; drop the
      `append_diagnostic` alternative, which would add a `CWF::Common` dependency the module
      does not have.
      **Name the field and the failure class; do not echo the line.** The offending text is
      model-written markdown from the artefact under review, and the sink is read by an agent —
      `unusable **Reviewers launched** line in <path>: <unknown reviewer name>` / `<empty>` /
      `<outside Task Reference>`, never the raw content.
      **Never degrade an invalid line to the map fallback** — that would make malforming the
      line the way to defeat it.
- [ ] **Absent line ⇒ the map alone.** No diagnostic; this is the normal state of every wf
      file written before this task.
- [ ] Add `.cwf/scripts/command-helpers/cwf-record-reviewers`: parse `--file` and
      `--reviewers`, call `reviewers_launched_set`, exit non-zero with a message on invalid
      input. It follows `cwf-checkpoint-commit`'s existing `FindBin`/`use lib`/`CWF::` shape.
- [ ] **Emit the roster without spaces** (`security,best-practice`). The same string is read
      by `reviewers_launched_get`, which trims, and passed to `--expect`, whose `split /,/`
      does **not** trim. A spaced roster would pass the denominator and hard-error the
      classifier with exit 1, killing reconciliation. Pin a spaced-roster case exercising both
      readers.
- [ ] `prove -r t/` green.

### Step 4: Contract documents
- [ ] `TaskState.pm` POD: update the `=head2` arity; replace "**The denominator is the fixed
      five-lens set**", and also the `=head2` lead sentence "every one of the **five** review
      lenses" — there are two five-lens claims in this POD, not one. **Keep the following
      sentence's meaning intact — a lens that died before its section was written must read
      as a missing state, not as an absent lens.** Document the croak and the union rule.
- [ ] `security-review.md` § "The anchor": "all five lenses terminal" → every lens the
      phase's MAP declares, plus every lens the record carries; point at
      `` `.cwf/lib/CWF/TaskState.pm` — `%PHASE_LENS_OVERRIDE` ``.
- [ ] `glossary.md` § "review anchor": same correction to the "five review lenses" clause.
- [ ] `plan-review.md` § "Pre-MAP resolvers", the two skip branches: record
      `### Best-Practice Review` when the 5th agent is not launched. **The `**State**:` line
      carries the bare token and the qualifier goes on its own line** — exactly the shape
      `cwf-testing-exec` already uses (`**State**: no findings` then
      `no findings: no applicable best practices`). A qualified token *on the State line* is
      not a key in `%REVIEW_TERMINAL` and reads non-terminal.
      **Do not "fix" that by loosening `%REVIEW_TERMINAL` to a prefix or `split /:/` match.**
      That would make `no findings: <any reason>` terminal for every lens and every phase,
      deleting the closed-token-set guarantee the whole anchor mechanism rests on. The Step 2
      guard case exists to make that repair impossible to land silently.
- [ ] `plan-review.md` § "The section block in the plan file": its state list is phrased
      entirely around *launched* reviewers ("A launched reviewer with no disposition at all
      is `error`"). After the change the block gains a section for a reviewer that was not
      launched, so add the counterpart bullet there — otherwise an editor reading that
      section deletes it as spurious. Confirm the `--expect` sentence still reads
      unambiguously now that a five-section block can accompany a four-name `--expect`.
- [ ] `security-review.md` § "The anchor" also gains the **D8 roster-line contract**: field
      name, vocabulary, no-spaces emission, one line only, absent vs invalid, **the wording of
      each diagnostic the reader can emit**, and the write-ordering prohibition.
      Anchor-determining behaviour must not have its only contract in an unregistered
      `SKILL.md`; this rides the hash update already budgeted for D7.
- [ ] `glossary.md` gains the *reviewers launched* term alongside the D7 correction.
- [ ] `plan-review.md` gains the D8 record step for the plan shape — one line, in the file D6
      is editing anyway.
- [ ] `cwf-testing-exec/SKILL.md`: add `## Gotchas` (first `##`, matching the sibling skills)
      with the denominator pointer; and the D8 record step.
- [ ] `cwf-implementation-exec/SKILL.md`: the D8 record step.
      **Both skills call the helper; neither formats markdown.** And the prohibition, stated
      in each: **the roster is written at MAP launch from the same variable passed to
      `--expect`, before the checkpoint commit, and is never recomputed from the reports that
      returned.** Recomputing it after reconciliation would make the denominator the set of
      sections present, which is exactly the collapse the POD sentence D7 protects forbids.
- [ ] Grep `.cwf/` and `.claude/` for surviving five-lens claims. Note
      `cwf-implementation-exec/SKILL.md`'s "all five" is a **true** statement about `f` and
      must survive the sweep.
- [ ] `docs/conventions/design-alignment.md` new-helper audit for `cwf-record-reviewers`, and
      its `Bash(...)` allowlist entry — without the latter every MAP launch prompts.

### Step 5: Integrity and validation
- [ ] `sha256sum` each of the **six** registered edited files listed in "Files to Modify",
      **plus a new manifest entry (path, sha256, `permissions`) for `cwf-record-reviewers`**;
      update `.cwf/security/script-hashes.json` in the same commit (`hash-updates.md`
      § "How").
- [ ] Restore recorded permissions on every edited `.cwf` file (the three docs are `0444`);
      `cwf-manage fix-security` if validate reports drift.
- [ ] `podchecker .cwf/lib/CWF/TaskState.pm` — Step 4 rewrites POD and none of the other
      gates parse it. `Pod::Checker` is core.
- [ ] `cwf-manage validate` clean.
- [ ] `prove -r t/` green.

## Code Changes

### Before
```perl
my @REVIEW_LENSES = ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment');

sub review_complete {
    my ($file_path, $repo_root) = @_;
    ...
    for my $lens (@REVIEW_LENSES) {
```

### After
```perl
my @REVIEW_LENSES = ('Security', 'Best-Practice', 'Improvements', 'Robustness', 'Misalignment');

# Phases whose reviewer MAP is narrower than the canonical five. Every other phase
# uses @REVIEW_LENSES above; no phase may map to an empty list (see D5).
# The MAPs are declared in:
#   .claude/skills/cwf-implementation-exec/SKILL.md   (five)
#   .claude/skills/cwf-testing-exec/SKILL.md          (two — this override)
#   .cwf/docs/skills/plan-review.md                   (five, fifth conditional)
my %PHASE_LENS_OVERRIDE = ( g => ['Security', 'Best-Practice'] );

sub review_complete {
    my ($file_path, $repo_root, $phase_letter) = @_;
    croak 'review_complete requires a phase letter a-j'
        unless defined $phase_letter && $phase_letter =~ /\A[a-j]\z/;
    ...
    my $expected = $PHASE_LENS_OVERRIDE{$phase_letter} // \@REVIEW_LENSES;
    return 0 unless @$expected;    # D5: an empty set must never read complete

    # D8: the roster the phase recorded may only WIDEN the expectation. An
    # invalid line is incomplete-with-a-diagnostic; an absent one is the normal
    # pre-D8 state and simply contributes nothing.
    my ($recorded, $why) = reviewers_launched_get(\@lines);
    if ($why) {    # $why is a CLASS, never the offending text
        carp "review_complete: unusable **Reviewers launched** line in $file_path: $why";
        return 0;
    }

    # Judge the union of "what this phase must record" and "what it did record".
    # A lens outside the phase's set is not required, but a non-terminal one is
    # evidence of an incomplete review wherever it appears — and running the SAME
    # body over both keeps the shape-specific Report: corroboration applied to it.
    # A separate second pass checking only the state token would drop that, and a
    # dangling pointer on an out-of-set lens would newly pass.
    my %want = map { $_ => 1 } (@$expected, @$recorded, keys %$states);
    for my $lens (sort keys %want) {
        # ... existing body, unchanged ...
```

The union is a **three-way** one: the map (expectation), the recorded roster (evidence of what
ran), and the sections present (evidence of what reported). Each can only add. Nothing in this
function can shrink the denominator, which is the invariant the whole design rests on.

The call site:

```perl
-    if (review_complete($wf_file, $root)) {
+    if (review_complete($wf_file, $root, $letter)) {
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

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

## Plan Review — implementation (superseded run, evidence only)

The first run reviewed revision `902a61f82982`, before the owner's ruling added D8. Its
reports are retained at
`implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/implementation/902a61f82982/`
and all five recorded findings, all applied. States are stripped to prose here so this
superseded block carries no live disposition: security raised the qualified-`**State**:` token
and the prefix-match loosening it would invite, the comment-only empty-set prohibition, and
the understated hash budget; robustness raised the corroboration-dropping second loop and the
non-mechanical TC8 migration; improvements raised the unnecessary fixture work and the
unnamed record-side alternative; misalignment raised the `CWF::Common` roster authority and
plan-review's second spec site; best-practice raised `//` vs `||`, the bare `use Carp`, and
the missing POD check.

A `cwf-misalignment-reviewer-changeset` agent was also launched in error during that run and
was **not** part of it — a changeset reviewer, not a plan reviewer; its report landed in
another task's scratch under the wrong phase. The correct `cwf-plan-reviewer-misalignment`
was relaunched.

**The owner's ruling on the BACKLOG fork is recorded in `c-design-plan.md` § D8**: candidates
(1) and (2) together. That decision is now carried by this plan and the open decision is
closed.

## Plan Review — implementation

Plan revision reviewed: `9fef5b1b24d58a7704fe36d525d9dc3679d8b821`
Run key: `9fef5b1b24d5`

### Security Review

**State**: findings

Summary: D8's read-side design is sound (three-way union, fail-closed on malformed, empty-set guard in code), but the new writer `record_reviewers_launched` inherits `record_review_anchor`'s placement rule without its input-validation rule — `anchor_set` validates its sha before forming the line precisely so a caller cannot inject text into `## Task Reference`, and an unvalidated roster name can write a second `**Review Anchor**:` line there. Also: the roster reader's return casing is unspecified so the union keys cannot match `%states`, and the tempting repair is a case-insensitive heading match that widens acceptance for every lens; and the invalid-roster diagnostic echoes the untrusted line verbatim into agent-read output. Minor: security-review-classify has no CWF::Common dependency today, so the `--expect` tightening adds one to the verdict parse authority; `use Carp qw(croak)` must also import `carp`.

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/implementation/9fef5b1b24d5/security.md`

### Best-Practice Review

**State**: findings

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/implementation/9fef5b1b24d5/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new wf-file writer duplicates the three-branch single-key-replacement body that already exists in TaskState's anchor_set (the plan names the wrong neighbour and only the insert-point helper as the reuse target), so extract a shared setter instead of transcribing the anti-duplicate-line rule; the roster-agreement assertion cannot be written because the lens list is a file lexical and needs promoting to a package variable; and tightening the reconcile helper's expected-reviewer check is billed as "same lib, few lines" when that helper imports no project module at all and would gain a new bootstrap and dependency.

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/implementation/9fef5b1b24d5/improvements.md`

### Robustness Review

**State**: findings

Summary: D8's roster reader is specified to validate lowercase names but never to map them back to canonical lens headings, so the three-way union would mix vocabularies and leave every rostered g- file permanently incomplete; the diagnostic uses an unimported carp and names a destination the file list forbids; and the roster is normalised leniently in TaskState but strictly in security-review-classify, so a space-separated roster passes the denominator and hard-errors reconciliation

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/implementation/9fef5b1b24d5/robustness.md`

### Misalignment Review

**State**: findings

Summary: D8's new writer is sited against record_review_anchor in cwf-checkpoint-commit rather than anchor_set in TaskState and breaks the module's <noun>_get/_set naming; it becomes the third Task-Reference-key writer, triggering the Rule-of-Three comment anchor_set carries without answering it; no helper entry point is named for the skills to call, so the sub has no in-tree caller and an unbudgeted seventh registered file plus a design-alignment audit are implied; carp is used but Step 1 imports only croak; and tightening --expect leaves three documented copies of the charset contract un-swept.

Report: `implementation-guide/255-bugfix-make-the-review-lens-denominator-phase-aware/plan-reviews/implementation/9fef5b1b24d5/misalignment.md`

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Every planned step executed, in order, plus Step 3b (D8) from the amendment. Eleven files
changed, six of them hash-registered and refreshed in the same commit. Two unplanned
additions: fence-awareness in the new scans (a defect in this task's own new code, found by
four reviewers independently) and `=encoding utf8` in five unrelated modules.

## Lessons Learned
The plan said "patterns first" and the implementation read the siblings — but read them for
*shape* rather than for *content*, and so copied the module's fence-toggle idiom into two
new scans without asking why six copies of it already existed. Noticing that a three-line
idiom recurs is the moment to stop; it surfaced instead as a review finding, and this task
added the ninth copy of a rule now scheduled for consolidation.

`[sort changeset_reviewers()]` parses as `sort SUBNAME LIST` — the sub becomes the
comparator and the list is empty. A temporary array, with a comment saying why it is not
house style, was the fix.

A gate written against one hand-picked path has the weakness of the manual check it
replaces. Generalising TC-D5 to a content-classified sweep found five more instances of the
very defect it was written for, in files this task would otherwise never have opened.
