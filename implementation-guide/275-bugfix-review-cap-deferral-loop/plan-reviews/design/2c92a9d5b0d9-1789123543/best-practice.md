<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 275
     Plan revision: 2c92a9d5b0d9e01dc9b7c21d272cda3e19fd77ff   Run key: 2c92a9d5b0d9-1789123543
     Over cap: no
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

- The AC19a amendment landed in prose and in none of the four specifications: **applied**
  as D11a. Your enumeration of the four — D3's Record cell, D2's route sentence, D3's NFR2
  cost claim, and the Interface Design flag list — is what made the fix complete rather
  than partial; the NFR2 cost claim in particular was an argument I would have left
  standing while it was no longer true.
- D14's shared function is the widest-blast-radius change with no stated interface:
  **applied**. D14 now requires name, return shape, the fence-array contract, level
  supply, and whether the signature reaches D12's reliance points. The fence-array
  observation is the concrete half — it decides whether five sites are a swap or a rewrite.
- TC-3's "replace or retire" offered as equal branches: **applied, and decided.** The
  oracle is **replaced**, by the mechanism you named — freeze the reader's current
  heading-scan as fixtures, which stays independent because it no longer shares code. Your
  point that this is the commit that simultaneously folds in three never-independently-
  checked fence-unaware parsers is what makes retirement the wrong default.
- The correction you volunteered on your own prior "17 helpers" claim is noted; the
  re-measurement (now two, this helper having landed) is recorded in the design.

# Author Response

## What I checked

I read the design plan whole, then the source list at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-275/best-practice-context-plan.out` — five directory entries, all enumerable and readable; no listed source was unreadable. For a design-phase plan whose deliverables are skill/doc text, one new Perl helper and a shared parser function, I assessed the `claude-code` design-tier files and the `skill-smells.md` explainer, and from the `perl` set `command-line.md`, `modules.md`, `documentation.md`, `testing-debugging.md`, `error-handling.md`, `io.md`. I did not read the `golang` or `postgres` trees (no Go, no Postgres here) nor the Perl code-layout files, which bind the implementation phase — a scoping judgement, not a check skipped.

I read the prior round's report for this lens (marker confirms `Reviewer: best-practice`, plan type `design`), the requirements-phase report for this lens, this round's worktree diff, and the supplied history of `.cwf/docs/workflow/workflow-steps/design.md`.

All four of the prior round's findings are visibly discharged and I am not re-raising them: D8 now weighs three remedies with the deny-rule option measured rather than unconsidered; D3 gained the "choose it when" column with the "defer only when the task will actually be split" condition; D7 places the irreversibility caveats under an explicit `#### Gotchas` header with the account referencing rather than restating; and the Interface Design carries the meta-options and splits write/IO failure out of exit `1`. One correction I owe: my prior report asserted "17 existing command-helpers already use `Getopt::Long` + `Pod::Usage`". The design measured that and found it false (one script). That claim was mine, unverified, and the design was right to strike it. The choice still stands on PBP 187/190 (`command-line.md`): five documented exit codes plus POD-driven help is the structural anti-drift form, and the design now names it as a deliberate departure from the prevailing hand-parsed pattern, which is the honest framing.

This round's new material is D12, D13, D14, the doc-scoped-artefact removal, and D11's AC19a amendment. Findings are against that.

## Findings

**1. The AC19a amendment — the review route now writes a record — landed in prose in D11 and Data Flow, and in none of the four places that specify the mechanism. The decision tree the last round produced now contradicts itself.**

D11's amendment and Data Flow step 6 both say the `(Halted)` section is *rewritten as a discharge record, not removed*, and that the review route costs "one helper call either way". Four load-bearing specifications still say the opposite:

- D3's route table, Review row: Record = "`(Halted)` removed; ordinary `## <Lens> Review` sections".
- D2's route sentence: "review removes it, waive rewrites it as `(Waived)`, defer rewrites it as `(Deferred)`".
- D3's NFR2 rationale: "the right thing is the cheap thing *because it is the thing with no extra step*. Reviewing costs one already-documented Bash invocation." D11 concedes that is no longer true; the residual asymmetry is only that waiving requires an authored reason.
- Interface Design: `(--waive | --defer) required, mutually exclusive`, `--reason` required, and Record shape enumerating `(Halted|Waived|Deferred)`. There is **no flag, no fourth heading qualifier and no reason-optional path by which the review route can record anything**, and `_has_deferred_code_review`'s widening to `\b(Deferred|Halted)\b` has not been checked against whatever that fourth qualifier would be.

This is not a tidiness point for two reasons. First, the Component Overview says the exec skills and `security-review.md` carry "the route table with its selection conditions" — so a stale Record cell ships verbatim into the artefact the agent reads at the halt, which is the Missing Decision Tree remedy (`skill-smells.md`, MDT 69%) being undone by a contradictory cell in the tree itself. Second, PBP 219 (`modules.md`, "design the module's interface first" — the rule the requirements round already applied once to `section_bounds`) is exactly what the Interface Design section exists to satisfy, and the interface as written cannot express the call the design now requires. An implementer reading `d-` will build a two-route helper and discover the third route has no invocation.

**Do**: pick the review-route record's heading qualifier and flag, add them to the Interface Design flag list and Record shape, state whether `--reason` is optional for it, assert it against the widened `_has_deferred_code_review` regex, and correct D3's Record cell, D2's route sentence and D3's NFR2 cost claim so the asymmetry argument matches what the routes now cost. Sources: `/home/matt/analysis/claude-code-best-practice/explainers/skill-smells.md` (MDT), `/home/matt/analysis/perl-best-practices/best-practice-analysis/modules.md` (219).

**2. D14's shared section-extent function is the design's widest-blast-radius change and is the one component with no stated interface.**

D14 mandates "one level-aware section-extent function in `CWF::MarkdownParser`, called by every reader", names seven call sites, and specifies the *rule* (terminate at same-or-higher level, fence-aware, derive level from the matched start line, refuse a non-ATX match). It does not give the function a name, a signature, a return shape, or — and this is the concrete gap — an answer to the problem D14 itself raises: `section_bounds` takes a caller-supplied per-line fence array, `cwf-markdown-reader` tracks fence state inline and has no such array. Whether the shared function takes `(\@lines, $re, $fence)`, computes the fence map itself, or returns a different shape than `section_bounds` determines whether this is a call-site swap or the "parse-loop rewrite" D14 says it is, and it determines what happens to the other five call sites.

`modules.md` 219 exempts only "a single-use internal package with one caller"; this is the opposite case — an `@EXPORT_OK` module with seven converging consumers, one of them the review-anchor read that § Constraints calls the widest silent-failure surface in the codebase. The requirements round raised precisely this against `section_bounds` and the author applied it as an interface acceptance; the design carries the level-derivation half forward and drops the signature half. The Interface Design section specifies the CLI to the flag, and says nothing about the function that seven sites will call.

**Do**: add the shared function's name, signature, return shape and fence-array contract to § Interface Design beside the CLI block, and say explicitly whether `section_bounds` is re-expressed in terms of it or replaced. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/modules.md` (219), with `/home/matt/analysis/perl-best-practices/best-practice-analysis/documentation.md` (98) for the POD/`podchecker` side the design already commits to correcting.

**3. D14 permits retiring `t/markdownparser.t` TC-3's independent oracle at exactly the moment convergence makes it most load-bearing, and leaves the choice to the implementer.**

D14 states TC-3 "must gain a replacement independent oracle or be retired with its coverage loss stated in the test file". Those two branches are not equivalent and the design does not choose. TC-3 exists because an oracle sharing its subject's implementation checks nothing — and D14 is the change that makes `cwf-markdown-reader` share `MarkdownParser`'s implementation, while simultaneously folding in three *fence-unaware* parsers whose fence handling has never been independently checked. `testing-debugging.md` 229/230 treats tests as the executable specification of an interface, and 237 is explicit that mechanical cleanliness is necessary and not sufficient: only tests demonstrate behaviour. Retiring the only independent check of fence-aware heading extent, in the commit that routes every reader through that one function, is the branch that should not be available by implementer default.

The replacement is cheap and the design has the material for it: freeze the reader's current heading-scan as a fixture-based oracle (expected heading sets over committed fixture documents), which stays independent precisely because it no longer shares code with the subject.

**Do**: make the replacement oracle the decision and record the mechanism in D14, rather than offering retirement as an equal branch; if retirement is genuinely intended, say which property goes unchecked afterwards and which other test covers fence-aware extent. Source: `/home/matt/analysis/perl-best-practices/best-practice-analysis/testing-debugging.md` (229, 230, 237).

## Not raised

- `cwf-markdown-reader`'s loss of its dependency-free property (`modules.md` 227/228 on dependency liability) is a deliberate, argued retirement recorded with its cost — a boundary, not a defect.
- D13's insistence on re-running a representative skill and grepping generated output, rather than source-level grep, is the correct application of the removal convention and answers the `review-report-preserve` `Over cap` case properly.
- D12's verification-at-the-point-of-reliance matches `security-design.md`'s persistence-oriented framing and `prompt-engineering-design.md`'s verification emphasis; I have no best-practice conflict with it.

Plan file reviewed: `/home/matt/repo/coding-with-files/implementation-guide/275-bugfix-review-cap-deferral-loop/c-design-plan.md`

```cwf-review
state: findings
summary: the amendment making the review route record its discharge was written into the rationale but not into the route table, the flag list or the record shape, so the plan now specifies a route with no way to invoke it and a cost argument it concedes is false; and the one shared parser function seven call sites will converge on is the single component given no signature or fence-array contract
```