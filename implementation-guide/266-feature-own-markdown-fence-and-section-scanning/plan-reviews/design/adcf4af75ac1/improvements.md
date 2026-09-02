<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 266
     Plan revision: adcf4af75ac139d0ccde416929f1d150f18cc4b9   Run key: adcf4af75ac1
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- drop the :crlf layer, reinstate the pattern form: applied — this is the design now; the measurement is recorded in D4 with both families
- fence_unclosed O_NOFOLLOW buys nothing at the third read: applied — see security 2
- drop wantarray for a single return shape: rejected — kept, but now cited to the in-tree precedent (CWF::Common::run_quiet) rather than argued from first principles, which was the reviewer's own stated fallback

## What I read

- Plan under review: `/home/matt/repo/coding-with-files/implementation-guide/266-feature-own-markdown-fence-and-section-scanning/c-design-plan.md` — in full.
- Prior plans declared **written**: `b-requirements-plan.md` — in full. `a-task-plan.md` — declared written, **not opened**; the b-plan and the two preserved prior reviews carry its content for this lens, and I say so rather than imply otherwise.
- Prior lens review: `.../plan-reviews/requirements/05a42f3c62ac/improvements.md` — in full; its marker names `improvements`/`requirements`/task 266, so it is mine. All seven findings applied; none re-raised. I also read my own design-phase report at `.../plan-reviews/design/929e6ec40975/improvements.md` (present in the plan's own review section) — findings 1–6 are visibly applied as D7 axis 4, `git archive`, the shared fixture directory, D12, D11 and D6's corrected consumer; finding 7 remains the standing owner decision. I re-raise none of them.
- Codebase: `.cwf/lib/CWF/MarkdownParser.pm` (whole), `.cwf/lib/CWF/Validate/SectionRefs.pm:205-294`, `.cwf/lib/CWF/TaskState.pm:300-344`, plus a `git grep -lI $'\r' -- '*.md'` sweep.

## Premise

Still sound; nothing in D1–D3 or the converged-caller set is excess, and I found nothing to cut from the rule itself. The amendment since the last run is D4, and that is where my findings are.

## Findings

**1. D4's `:crlf` layer pair is more mechanism than the problem needs, and its measurement is one-sided — the superseded predecessor is the smaller option and does the same job.** D4 credits the layer with closing the `SectionRefs` CRLF defect and says it "supersedes" a form that absorbed the terminator in the two closing patterns. I ran both.

The pattern form fixes the defect. Donor rule, unchanged except `[ \t]*\z` → `[ \t]*\r?\n?\z` in the two closing patterns, against D4's own CRLF fixture:

```
unclosed=0 line4=[after]
```

That is exactly the row D4 records as broken. No IO layer, no cross-module invariant, no write-handle edits.

The layer form, meanwhile, does not hold the property D4 claims for it. `binmode($out, ':crlf')` performs LF→CRLF translation on output on **every** platform when pushed explicitly — it is not a no-op on Unix. Reading and writing an **LF** file through the paired layers:

```
in:  a \n b \n        out: a \r \n b \r \n
```

D4's "Measured: the read/write pair round-trips a CRLF file byte-for-byte" is true and irrelevant: `git grep -lI $'\r' -- '*.md'` returns **nothing** — no tracked markdown in this repo has a CR. Every file `status_set` rewrites is LF, and under D4 as written `CWF::TaskState.pm:328`'s `print $wfh @lines` converts the whole file to CRLF. That contradicts the design's own Constraint ("`@all_lines` round-trips byte-identical"), b-plan FR4 and AC3, and it does so at the site D4 names as "the paired-layer rule's principal site". The prohibition meant to protect byte identity is what breaks it.

**Action**: drop the `:crlf` layer, and reinstate the pattern form as the whole of D4. What that deletes: the paired-layer prohibition and its two Constraints bullets, the "choice of spelling" table, the write-handle edits at `status_set`, `SectionRefs`, `Backlog` and `MarkdownParser`, two Validation checklist items, and an unmechanised invariant ("every read that gains `:crlf` must have its matching write gain it") that no test can enforce and that every future reader of these files inherits. What remains is one optional character in two patterns, inside one function.

**Trade-off, stated rather than assumed**: the layer buys two things the pattern form does not. (a) `chomp` in `TaskState`'s six loops stays half-correct on CRLF input — but that is the status quo, is not required by any FR, and has no live consumer in this repo. (b) Lines keep a `\r` in memory, so a caller pattern anchored `\s*$` sees it; that is also the status quo at every one of those sites. Against that, the layer's cost is a measured corruption of the write path and a permanent invariant. The pattern form wins on R1 before the R3 argument is even reached.

Two consequential edits follow: D4's "supersedes two earlier forms" paragraph is inverted and should be rewritten as a rejection of the layer with this measurement attached; and the interface note in § "Interface Design" that a `\r` reaching `fence_map` is a caller error routed into `unclosed` becomes wrong — a `\r` is then ordinary input, and the `unclosed` signal goes back to meaning only what NFR5 says it means.

**2. `fence_unclosed`'s `O_NOFOLLOW` posture is a security stance at one of three reads of the same path in the same module, and buys nothing where it is placed.** § "Interface Design" gives `fence_unclosed` a no-symlink-follow open and a stated "open posture … so the next reuse inherits a decision". Its sole caller is `status_set`, which has already opened that exact path through `find_field_line`'s plain `open` (`MarkdownParser.pm:55`) and is about to `open '>'` it (`TaskState.pm:327`). A guard on the third read of a path already opened twice unguarded closes no window; it just makes one of three sibling functions behave differently for a reason the module cannot explain locally. **Action**: use a plain `open`, matching `has_section` and `find_field_line`, and delete the posture paragraph. **Trade-off**: if the maintainer wants `O_NOFOLLOW` here, the finding is that it belongs on all three reads and is then a different task — raising it at one site records a decision the module does not actually hold.

**3. `wantarray` in `fence_map` adds a second return shape to close a footgun that already fails loudly.** D2 defines scalar context so `my $fence = fence_map(\@lines)` does not silently bind `$unclosed`. The failure it prevents is `Can't use string ... as an ARRAY ref`, thrown at the first `$fence->[$i]` — immediate, unmissable, and never a wrong answer. **Named alternative**: return the pair only, and document the calling form as `my ($fence) = fence_map(\@lines);` — plain Perl, one shape, no branch, no per-shape test, and it is what twelve of the thirteen callers write anyway. **Trade-off**: the `wantarray` version is friendlier to a caller who writes the scalar form by habit; the cost is a context-sensitive function in a design whose own Architecture Preferences say "Explicit over implicit", plus two return contracts for every future reader to hold. Minor either way — I would take the single shape, but a stated preference for the guard is a defensible answer, not a defect.

## Considered and rejected

Cutting D7's driver down to the two axes with the sharpest consumers (field extraction and `review_complete`). It should lose: axis 4 exists because `Backlog`'s old rule is a *different* naive rule that no other axis reaches, and axis 2 is the only measurement of the alignment-set consumer. The apparatus is now proportionate to a change touching every tracked `.md`.

## Net

The rule, its callers and D7 are right-sized; I found nothing left to cut there. Finding 1 removes an IO-layer mechanism, a prohibition, four write-handle edits and two checklist items, and removes a measured write-path corruption with them. Findings 2 and 3 are small surface reductions at `fence_unclosed` and `fence_map`. None touches the goal or a named deliverable, and the open context-inheritance owner decision is unaffected.

```cwf-review
state: findings
summary: pushing a CRLF translation layer on the write handles rewrites every LF file it touches as CRLF, breaking the byte-identity contract the layer was added to protect — absorbing the terminator in the two closing patterns fixes the same CRLF defect with none of that mechanism
```