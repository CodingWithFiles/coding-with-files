<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 282
     Plan revision: 17f5149daca1da01e373994c462e441ca6a84692   Run key: 17f5149daca1-1790197320
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 slug_is_canonical in Common needs a copier-private constant, one caller: moot — dropped in favour of the equality check (improvements 1).
- 2 glossary slug entry says "truncating": applied — D1 corrects it to "refused past SLUG_MAX_LEN (50)" and states the canonical form.
- 3 D3 contradicts D13; D8 plural copiers: applied — D3 uses tightened parse_dirname; D8 line names template-copier-v2.1.

**Misalignment review: Task 282, c-design-plan.md (design), round 2**

**Inputs.** The prior-round design report's marker names the misalignment lens, and I checked its three findings against the current file. All three are still applied: D3 uses its own anchored match and never feeds raw input to `parse_dirname`, D11 cites the structural-map abstraction, and D10 uses `git grep -z`. The requirements-phase report's three findings are applied too: D13 names one element parser and one branch producer (`format_branch`), and D14 runs the removal audit. The change records show that this round rewrote D8, superseded D12, added D13, D14 and the owner-decisions block, and updated the component and interface tables. I reviewed those against the whole file. The alignment set shows `defects: 1` (the `central-template-pool` applies-when was truncated) and `dropped: 0`. I did not need the one source-history artefact that was supplied (design.md). None of the 6 missing ones affected this lens.

**Confirmed.**
- `format_branch` is at `TaskPath.pm:735` and builds `<type>/<num>-<slug>`, which matches the glossary's task-branch entry.
- `generate_slug` is in `CWF::Common`.
- `off_set_files` is a real "reported, not a violation" accessor that `cwf-manage:738` consumes. It lives in `CWF::Validate::Workflow`, but D13 cites it only as the pattern to follow.
- `parse_element` has two callers (`resolve_any` and the copier). It coexists with `parse_dirname` as an explicitly scoped choice that cites an existing BACKLOG entry, which answers the dead-code "Parallel implementation" heuristic.

**Findings**

1. **`slug_is_canonical` is placed in `CWF::Common`, but the limit it needs, `SLUG_MAX_LEN`, is a constant local to the copier** (`.cwf/scripts/command-helpers/template-copier-v2.1:72`, used at `:126`). As written, either the check reaches a constant it cannot see, or it gets a second copy of `50`. It also has exactly one call site (the copier), so the dead-code "Single-callsite abstraction" and "Public API without internal use" heuristics apply to a new export from `CWF::Common`.
   - Fix: keep `slug_is_canonical` private in `template-copier-v2.1` next to `SLUG_MAX_LEN`, where the existing length check at `:119-129` already lives.
   - Alternatively, move the constant into `CWF::Common` and have the copier import it, so the limit has one home. Either way, the design should say which.

2. **D13 defines a canonical slug, but the glossary's `slug` entry disagrees with the code, and the design does not touch it.**
   - `.cwf/docs/glossary.md:794-799` says a slug is made by "truncating to 50 characters". The copier refuses a slug over 50 characters rather than truncating it (`template-copier-v2.1:126-128`).
   - D13 makes "idempotent under `generate_slug`, length ≤ `SLUG_MAX_LEN`" the canonical form. D1 already edits the glossary as the one home for terms (FR1).
   - Fix: add the glossary `slug` entry to D1/D13's edits. Correct "truncating" to "refused past 50", state the canonical-form rule there, and have the code comment cite it.

3. **Minor: D3's text now contradicts D13.**
   - D3 still specifies "a local `\A…\z`-anchored match" with "its own anchored match". D13 says D3's classifier calls `parse_element`, "replacing its local match".
   - The component overview still lists "Pool templates and copiers" (plural) under D8, although D14 leaves one copier.
   - Fix: make D3 say it calls `CWF::TaskPath::parse_element`, and make the D8 line name `template-copier-v2.1`.

```cwf-review
state: findings
summary: new shared slug-canonical check depends on a slug-length constant that lives only in the copier and has one caller; the glossary slug entry says slugs are truncated at 50 while the code refuses them and is not updated; ancestry-check text still describes a local regex the element parser now replaces
```