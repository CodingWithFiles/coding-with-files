## What I read

Sources listed in `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-265/best-practice-context-implementation-exec.out`, all four directories enumerated and read:

- **perl** — `/home/matt/analysis/perl-best-practices/best-practice-analysis/`: read `subroutines.md`, `error-handling.md`, `regular-expressions.md`, `documentation.md`, `modules.md`, `static-analysis.md`, `testing-debugging.md` in full. These are the chapters the changeset's content touches (return conventions, sentinels, patterns, module interface, mechanical enforcement, test discipline).
- **claude-code** — `best-practice-analysis/` and `explainers/`: `coding-best-practices.md` and `skill-smells.md` read. **No applicable content**: the changeset contains no `SKILL.md`, no `.claude/` configuration, no hook and no agent definition.
- **golang** — `best-practice-analysis/`: enumerated; **no applicable content**. The changeset is Perl, Markdown and JSON. The Go-specific material (`error-handling.md`, `api-design*.md`, `abstraction*.md`) is expressed in terms of Go's error values, interfaces and package layout, none of which has a mapping I could apply without inventing one.
- **postgres** — `best-practice-analysis/`: enumerated; **no applicable content**. No database, schema or query in the changeset.

The changeset itself I read in full (5,931 lines, five chunks), including the production portion — `CWF::TaskLayout` in its entirety, the `CWF::TaskState` reshaping, `CWF::Validate::PerlConventions`' new rule table, the `WorkflowFiles`/`V20` C4 change, the router default, and the nine migrated consumers. I also verified two facts directly in the tree rather than inferring them from the diff: `wantarray` appears in `.cwf/lib` only at `CWF::Common.pm:282,291`, and 14 of the modules under `.cwf/lib/CWF` carry POD while `CWF::TaskLayout`, `CWF::TaskPath` and `CWF::WorkflowFiles` do not.

## What is consistent

Worth stating because the changeset is unusually strong against several of these and a one-sided report would misrepresent it.

`testing-debugging.md` 232/234 ("write test cases that fail", "add the failing test before you debug") are discharged better than the guideline asks: the three red-at-baseline observations at `8bf3ce2d`, and then the Revert-Check — four changes backed out at runtime with the *committed* tests observed failing — which closes the gap 234 does not name, that a baseline harness proves things about code you then deleted.

`regular-expressions.md` 149/150 hold at every new pattern: `phase_stem_of`, `task_type_of` and `clamp_name` are all `\A`/`\z` anchored, so none has the `$`-accepts-trailing-newline hole Schwartz sharpens. 157's collision is decided correctly — `[A-Za-z0-9._-]` in `clamp_name` is the narrower ASCII choice, which is right for a filesystem-name validator.

`error-handling.md` 176 holds: every new diagnostic is `carp` from library code, not `warn`, and the messages are literal with filesystem-derived text confined to the dedup key. `modules.md` 227 (core only) holds throughout, tests included. `testing-debugging.md` 238 holds: every shim is `no warnings 'redefine'`, category-named and block-scoped.

## Findings

**1. The scalar-context contract is prose plus a narrow regex, where `wantarray` is the mechanism the sources name and the codebase already uses.**
Source: `perl-best-practices/subroutines.md` §119–120 ("be explicit about what you return and in which context"; `wantarray` is the named mechanism for a sub whose scalar answer must be deliberate) and `documentation.md` §96 ("a comment can lie, code can't" — before writing a comment, ask whether the code can carry the constraint).

`CWF::TaskState.pm` states the contract in POD — "**CONTRACT — SCALAR CONTEXT ONLY.** No consumer may call `state_done` or `state_achievable` in list context" — and enforces it with `@PHASE_SET_RULES` row 4:

```perl
pattern => qr/\bmy\s*\(?\s*\@\w+\s*\)?\s*=\s*(?:CWF::TaskState::)?
              state_(?:done|achievable)\s*\(/x,
```

That catches one shape. It does not catch `my ($pct) = state_done($d)` used as a boolean (a one-element list assignment is 1, hence true, on exactly the "unknown" answer), `push @a, state_done($d)`, `map { state_done($_) } @dirs`, `foo(state_done($d), $x)` (where an empty-or-one-element return shifts the arity), or `return state_done($d)` from a list-returning sub — which is the propagation hazard `_calculate_task_progress` had to be hand-patched for with `scalar` in this very changeset, at `TaskContextInference.pm`. Three call sites now carry a hand-written `scalar` prefix that the contract requires and nothing checks.

`PerlConventions.pm`'s own "NOT A ROW, deliberately" block applies precisely the right test to two omitted rules — "a rule that fires on a shape gets trusted as coverage it does not have" — and then does not apply it to row 4, which the file and `g-testing-exec.md` both present as having closed the gap ("strictly stronger" than the planned grep). It is stronger than a grep and weaker than the contract.

`wantarray` is house idiom, not a new dependency: `CWF::Common.pm:282` and `:291` already use it. A single `croak '[CWF] TaskState: state_done is scalar-context only' if wantarray;` at the head of each function makes the POD contract self-enforcing for every shape at once, and row 4 then becomes a compile-time-cheaper duplicate rather than the only guard. The tension to weigh, which is real: NFR5 asserts "nothing new throws", so the non-throwing variant is `carp` in list context, or PBP 120's other option — return the obvious scalar via `wantarray ? () : $answer`, which makes the list-context reading correct instead of merely forbidden.

**2. `return undef` inverts PBP 124, and the veto is re-argued per site rather than recorded once.**
Sources: `subroutines.md` §124 ("Use a *bare* `return;` to signal failure … `return undef` yields a one-element list `(undef)` in list context — which is *true*") and `static-analysis.md` § "A worked `.perlcriticrc`", idiom 2 ("Document every veto … we keep notes in here as to why we are making these choices").

The changeset uses explicit `return undef` at eleven sites (`state_done` ×3, `state_achievable`, `_calculate_task_progress`, `clamp_name` ×3, `phase_stem_of` ×2, `task_type_of` ×2). This is not a clean divergence — `static-analysis.md`'s worked config lists `[-Subroutines::ProhibitExplicitReturnUndef] # too many legitimate return undef on failure` as a normal, documented veto, and the arity argument the code makes (a bare `return;` in an argument list silently shifts the caller's parameters) is a genuine counterweight PBP concedes under "When not".

What diverges is *where the veto lives*. The source's discipline is one curated, committed statement of the project's 10%. Here it is argued afresh in-file at `TaskState.pm` ("`return undef`, not a bare `return` — see the contract above… the same explicit form is already used unmarked at `CWF::Backlog.pm`, and `CWF::SecurityReview.pm`… there is no `.perlcriticrc` and no critic run"), again at `state_achievable`, again at `_calculate_task_progress`, and again as `TaskLayout`'s module-level "none throws". Four restatements of one decision is the same accretion the task exists to remove, applied to the house rules rather than to the code. One entry in `docs/conventions/perl.md` — or a `.perlcriticrc` carrying the veto and its reason, even if nothing runs `perlcritic` — is the source's answer, and each site then cites rather than re-derives.

**3. Row 3's source-text pattern is narrower than the reasoning attached to it claims.**
Source: `regular-expressions.md` §164–165 (build regexes from tables and from `qr//` fragments) and `static-analysis.md` (policy names as stable, checkable references; PPI-based analysis rather than text matching).

```perl
pattern => qr/(?:\^|\\A)\[0-9\.\]\+-\(\[a-z\]\+\)-/,
```

The comment above it makes a careful argument about closing a "one-character gap" — a copy written to house style with `\A` rather than `^` — and concludes "a one-character gap in a rule written to catch a recurrence is not a net, it is a hole." The pattern still misses `[\d.]+`, `[0-9\.]+`, `([a-z]{1,})`, a `qr{…}x` spelling, and any pattern assembled from `qr//` fragments — which is the composition style §164/165 *recommends*, so the recommended way to write the fourth copy evades the rule that exists to catch it. The finding is not that the row should be dropped; it is net-positive and TC-P1b pins both anchors. It is that the comment's confidence should be brought down to what the pattern covers, exactly as the file's own "NOT A ROW" block does for the two rules it declines to write. As it reads, the next maintainer will trust it as coverage of the sniff rather than of one spelling of it.

**4. The new owner module's interface documentation is comments, and a POD contract was converted into one.**
Source: `documentation.md` §85 ("Keep user documentation (POD) separate from technical documentation (comments)" — POD answers *how do I use this*, comments answer *why is it built this way*) and §88 (user documentation belongs in the source file as POD).

`CWF::TaskLayout` is called by nine consumers and returns four distinct hashref shapes whose keys are the whole contract. All of it — `resolve`'s two return shapes, `compare`'s five keys, `next_phase`'s four answers, `clamp_name`'s refusal semantics — is `#` comments. `perldoc CWF::TaskLayout` shows nothing. In the same commit, `CWF::TaskState`'s `=head2 phase_set` POD block was deleted and its substance re-homed as a comment block in the new module.

Honest qualification: this is *not* a break with the file's neighbours. `CWF::TaskPath` and `CWF::WorkflowFiles` are comment-documented too, and `TaskLayout`'s header explicitly inherits that convention. The divergence is the direction of travel — a contract that gained consumers moved from `perldoc`-visible to source-only — and one concrete consequence: `t/checkpoint-anchor.t` TC-D5 runs `podchecker` and is the repo's only documentation gate. It fired in this changeset (it caught V20.pm's missing `=encoding utf8`), and the new module's entire documentation sits outside it. §85 does not require the whole module to be POD; a `=head1 NAME` / `=head2 resolve` / `=head2 compare` block carrying the return shapes, with the reasoning left in the comments where it belongs, satisfies both halves of the split.

**5. `@EXPORT_OK` in `CWF::TaskLayout` has no importer.**
Source: `modules.md` §219 ("A module *is* its interface … the published API is the expensive, permanent part") and §223.

```perl
our @EXPORT_OK = qw(resolve compare index_of next_phase phases_before
                    phase_names_union clamp_name);
```

Every one of the nine consumers writes `use CWF::TaskLayout ();` and calls fully qualified. That is a deliberate and good choice — `t/subtask-gate.t` and `t/phase-set-consumers.t` both note that fully-qualified calls remove the importing-package-glob trap their shims used to need — but it leaves seven published names with zero users. `CWF::WorkflowFiles.pm`, in this same tree, states the rule the changeset then declines to apply: "An export with no importer is surface for nobody." Either drop the list or shrink it to what is actually imported.

**6. Three of the owner's seven functions are extracted at one use.**
Source: `modules.md` §220 (the Rule of Three: written once → inline; duplicated → subroutine; duplicated across files → module).

`phases_before`, `next_phase` and `phase_names_union` have exactly one caller each (`security-review-changeset`, `cwf-checkpoint-commit`, `CWF::Validate::TemplateRefs`). §220's carve-out — centralise on the second use when the fragment is correctness-critical — does cover `next_phase` and `phases_before`, since both encode the undeterminable/unknown/last discrimination that is this task's subject, so I would not act on those. `phase_names_union` is the one that is neither duplicated nor correctness-critical: it is a union query with one caller, placed in the owner by admitted necessity (the circular-`use` deviation recorded in `f-`) rather than by fit, and its own comment says so. Weakest of the six; recorded for completeness rather than as something to change now.

```cwf-review
state: findings
summary: a scalar-context rule stated in prose and half-checked by a regex where Perl's own wantarray would enforce it, a per-site rather than project-level record of the return-undef veto, and a new owner module publishing seven exports nobody imports
```