## What I read and what I checked it against

The source list gave four tags. Three of them have no surface in this changeset, and I checked rather than assumed:

- **golang** (`/home/matt/analysis/golang-best-practice/best-practice-analysis/`) — no Go in the diff. Enumerated and skimmed the index; nothing applicable.
- **postgres** (`/home/matt/analysis/postgres-best-practice/best-practice-analysis/`) — no SQL, schema or connection code. Not applicable.
- **claude-code** (`/home/matt/analysis/claude-code-best-practice/best-practice-analysis/`, `.../explainers/`) — I read `explainers/skill-smells.md` and `best-practice-analysis/coding-best-practices.md`. These govern `SKILL.md`, `CLAUDE.md`, `.claude/settings*.json`, hooks and agent files. The diff touches none of them; it changes `.cwf/docs/glossary.md` and `.cwf/docs/abstractions/central-template-pool.md`, which are reference documents the alignment machinery reads, not skill bodies. `skill-smells.md`'s Buried Gotchas / Missing Caveats framing is the nearest thing, and it grades a different artefact class. Nothing applicable.

That leaves **perl** (`/home/matt/analysis/perl-best-practices/best-practice-analysis/`), which is the whole of the applicable set. I read `subroutines.md`, `error-handling.md`, `modules.md`, `documentation.md`, `regular-expressions.md`, `values-expressions.md`, `control-structures.md`, `builtin-functions.md`, `naming-conventions.md`, `testing-debugging.md`, `static-analysis.md` and `miscellanea.md`, and read the changeset in full across ten chunks.

Much of the changeset is *well* aligned with these sources and I want to say so before the findings, because the findings are narrow against a large surface. `@PHASE_SET_RULES` replacing a bespoke `if` is exactly `control-structures.md` #78's dispatch/lookup table. `carp` from library code is `error-handling.md` #176. Anchors are `\A`/`\z` throughout (`regular-expressions.md` #149/#150), the new `state_metric_context` pattern carries `/x` (#147), and the `[a-z]`/`[A-Za-z0-9._-]` classes are the deliberately-narrow ASCII choice #157's cost note calls correct. `CWF::Validate::Workflow`'s `my @OFF_SET` + `off_set_files()` accessor is `modules.md` #225 done right. The `return undef` decision is the one `subroutines.md` #124 warns against, but the changeset states the reasoning, invokes #124's own "when not" clause, and cites the file by name — that is an argued departure, not a drift, and I am not counting it as a finding.

## Findings

**1. The new list-context validator row does not catch the shape this task itself had to fix.** `@PHASE_SET_RULES` row 4 (`CWF::Validate::PerlConventions`) matches only `my [(]@name[)] = [CWF::TaskState::]state_(done|achievable)(`. In the same changeset, `CWF::TaskContextInference::_calculate_task_progress` was corrected from `return CWF::TaskState::state_achievable($task_dir)` to `return scalar CWF::TaskState::state_achievable($task_dir)`, with an in-file comment stating why: a bare `return f()` propagates *this* function's caller's context, so a list-context caller puts `state_achievable` in list context — "the one thing its contract prohibits". Row 4 would not have flagged that line. Nor `push @x, state_done($d)`, nor `(state_done($d))[0]`, nor `return (state_done($d))`. The row's own comment asserts it covers "the one part of it that IS call-shaped and therefore mechanically checkable", and the adjacent `NOT A ROW, deliberately` block enumerates two accepted omissions (numeric use, comparison scan) without naming this one — so a reader is left believing the call-shaped half is closed when the commonest call-shaped instance in the tree, the one repaired thirty files earlier in the same diff, sits outside it. `subroutines.md` #119/#120 is the reference: context-sensitivity is a property of the *return expression*, and `return scalar …` is the named remedy — which makes `return …state_(done|achievable)(` as call-shaped as the assignment form. Either widen the row or move this case into the reasoned-omission list, because the gap is currently invisible.

**2. `CWF::TaskLayout` ships no POD, and the POD it replaced was deleted in the same commit.** `documentation.md` #85 is the chapter's anchor: POD answers "how do I use this?" for people who *use* the code; comments answer "why is it built this way?" for people who *change* it. #88 puts the first in the source file as POD. The changeset deletes `=head2 phase_set($task_dir, $task_type)` — Returns block, condition space, the `detect_format` non-collision note — from `CWF::TaskState.pm`, and re-expresses the same contract as `#` comments in a new 378-line module with zero POD constructs. `perldoc CWF::TaskLayout` is empty for the module the changeset installs as the consumer-facing owner of nine call sites, while the two backends it dispatches to (`WorkflowFiles/V20.pm`, `V21.pm`) and the module it took the function from (`TaskState.pm`) all keep theirs. The comment blocks also mix both audiences in one run — `Args:`/`Returns:` sit inside multi-paragraph design rationale — which is precisely the split #85 exists to make. I note the tree is genuinely mixed (`WorkflowFiles.pm` and `PlanningGuard.pm` are comment-documented, `SubtaskGate.pm` is POD-documented), so this is not a house-style violation; the finding is the *regression* — a documented interface became an undocumented one, and the podchecker gate that `t/checkpoint-anchor.t` TC-D5 fired on V20's missing `=encoding` has nothing to check in the new owner.

**3. A test now reads `%PHASE_SET_EXEMPT` across a module boundary, and the comment forbidding exactly that was deleted to make room for it.** In `t/phase-set-consumers.t`, TC-21's removed lines said:

> `# The second half goes through the public API rather than reading %PHASE_SET_EXEMPT across a module boundary — which would make that hash part of the interface, and would keep passing after a rename that broke the exemption.`

The replacement adds `ok(!$CWF::Validate::PerlConventions::PHASE_SET_EXEMPT{'.cwf/lib/CWF/Validate/TemplateRefs.pm'}, ...)`. This is `modules.md` #225 head-on — "Never make variables part of a module's interface … a package variable in the interface couples callers to your internal storage" — and the specific failure mode the deleted comment predicted is now live: rename the hash, or re-key it on absolute paths, and this assertion passes silently while asserting nothing. The observable fact the subtest wants ("the belt rule does not fire for this file") is already asserted two lines below through `validate($ROOT)`, which is the public API. The old reasoning was not answered, it was removed; if the coupling is now judged worth it, that judgement needs to replace the argument rather than delete it.

**4. A void-context ternary whose branches are side-effecting statements.** `CWF::Validate::Workflow::_collect_off_set`:

```perl
defined $ok ? push(@safe, $ok) : $hidden++;
```

`control-structures.md` #79 admits the tabular ternary *when producing a value* and states the exclusion directly: "**When not:** each branch does *work* (side effects, multiple statements) — that's an `if/elsif`". `builtin-functions.md` #111 carries the same instinct for `map`/`grep` in void context (`ProhibitVoidMap`/`ProhibitVoidGrep`). Nothing consumes the ternary's value; both arms exist for their effect. A two-branch `if`/`else` is one line longer and says what it does. This sits inside the security-load-bearing clamp loop, which is where the boring form earns most.

**5. A `do { }` block wrapping a single expression, solely to host a comment.** Same subroutine:

```perl
my $cmp = do {
    # An undeterminable directory produces no off-set report, ...
    CWF::TaskLayout::compare($task_path);
};
```

The block does nothing the assignment would not do; the comment sits equally well above `my $cmp = CWF::TaskLayout::compare($task_path);`. `documentation.md` #93 puts explanatory prose in full-line comments, and `miscellanea.md` #247 ("write the obvious, boring version") applies to expression as well as algorithm. The added cost is that `do BLOCK` is the construct `control-structures.md` #80 documents as a trap — "not a real loop … `next`, `last`, and `redo` do not work inside it" — so a reader meeting it here has to establish that this one is a plain block-expression before moving on.

**6. `grep` used as a boolean set-membership test, at a site this changeset rewrote.** `CWF::WorkflowFiles::template_phase_entries` now reads `unless (grep { $_ eq $type } @SUPPORTED_TYPES)`, and `CWF::SubtaskGate::_blocking_phases` keeps `if (grep { $_ eq $child->{type} } qw(bugfix chore hotfix))`. `values-expressions.md` #50 is explicit that "is X one of these fixed strings" is a hash lookup — `my %is_supported = map { $_ => 1 } @SUPPORTED_TYPES;` then `$is_supported{$type}` — and `control-structures.md` #73 adds that for a *boolean* answer `any` (core `List::Util` since 5.20, so no dependency cost under the project's core-only constraint) is preferred over `grep`, which scans the whole list without short-circuiting. Both lists are tiny, so this is readability rather than speed — but `@SUPPORTED_TYPES` is the canonical fixed set the whole C4 change turns on, and #50 names that as the table-lookup case. Low priority; recorded because the first site was touched here.

**7. Minor — an unreachable `// 0` in the new sort comparator.** `CWF::SubtaskGate::_blocking_phases`:

```perl
@blocking = sort { ($rank{ $a->[0] } // 0) <=> ($rank{ $b->[0] } // 0) } @blocking;
```

Every element of `@blocking` is drawn from `$cmp->{missing}` or `$cmp->{present}`, both of which `compare()` derives from `$layout->{files}` — the same list `%rank` is built from. The fallback cannot fire. `documentation.md` #96 / `miscellanea.md` #247: a defensive default that cannot fire reads to the next maintainer as "this can happen", and it silently chooses *first* rather than *last*, which would be the wrong direction if the invariant ever broke — an unranked entry would be promoted to the head of the operator-facing blocking list. Either drop it or make it `9e9`.

## Recorded, not re-raised

`modules.md` #223 ("export by request; default to exporting nothing") is breached by `CWF::TaskLayout`'s seven-name `@EXPORT_OK` with zero importers — every consumer calls fully qualified after `use CWF::TaskLayout ()`. The changeset already records this under Pass 2 "Findings NOT acted on" (best-practice 5, improvements 6, misalignment 5) with a stated reason. I am not re-raising it, only noting that the same diff quotes `CWF::WorkflowFiles`'s own line — "an export with no importer is surface for nobody" — so the project's internal position and #223 agree, and the deferral is against both.

## A standing observation, not a finding

`static-analysis.md` is the applicable reference for the whole `@PHASE_SET_RULES` mechanism, and its position is that mechanical enforcement belongs in `Perl::Critic`, where each rule is a PPI-parsing Policy module with a citeable name, a severity, `## no critic` line-level exemption, and `Test::Perl::Critic` under `xt/`. The changeset's in-file comment notes "there is no `.perlcriticrc` and no critic run" as an observation and moves on. Finding 1 is the concrete cost of the regex-over-stripped-source substitute, and row 3's pattern — keyed to the literal spelling `(?:\^|\\A)\[0-9\.\]\+-\(\[a-z\]\+\)-`, widened by hand after the author noticed `^` vs `\A` would miss the next copy — is a second instance of the same brittleness.

I am **not** filing this as a finding, because `Perl::Critic` is not core Perl and this project carries a hard core-modules-only constraint that would forbid adopting it. That constraint is the answer to `static-analysis.md` here, and it is a good one. What is missing is that the answer is nowhere in the file: the comment records the absence of a critic run as a fact rather than as a decision, so a future maintainer weighing a fifth row has the observation without the reasoning. Worth one sentence next to `@PHASE_SET_RULES`.

```cwf-review
state: findings
summary: the new list-context validator row misses the return-propagation shape this same task had to repair by hand; the new owner module ships no POD where the POD it replaced had it; and a test now asserts on a package hash across a module boundary after deleting the comment that forbade it
```