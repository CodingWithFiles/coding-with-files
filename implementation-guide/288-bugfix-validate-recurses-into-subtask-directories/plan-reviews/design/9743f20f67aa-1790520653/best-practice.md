<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Plan type: design   Task: 288
     Plan revision: 9743f20f67aaddfc8d194a8add60037dd7f841d2   Run key: 9743f20f67aa-1790520653
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- The `num` field gets corrupted by parse_dirname's empty-list return: applied. D2 requires `my ($num) = parse_dirname($name)` before the value is stored, plus a unit test that checks `num => undef` with the other fields intact.

I checked the design against the Perl best-practice sources: error-handling.md, subroutines.md, and a grep across io.md and builtin-functions.md. I also scanned the golang abstraction and design material. The claude-code and postgres sources don't apply to a Perl validator walker. For context I read `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Consistency.pm:106-134` and `/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskPath.pm:813-825`.

**What the design gets right**
- **Throwing (PBP 171, 176):** start errors `croak`. An absent start returning an empty list is the accepted "not found" case (171 "when not").
- **Callbacks:** a missing callback croaks and names the argument. Callback bugs propagate instead of being relabelled.
- **Catching:** the design adopts the Consistency trap. That trap copies `$@` into a lexical straight away, which covers PBP 184 and the falsy-`$@` trap. It also rethrows anything it doesn't recognise (PBP 182).
- **Matching on a message prefix:** PBP 180 prefers exception objects over matching message text. The trap matches an exported `$UNREADABLE_PREFIX` constant, which is the project's existing contract, and the core-only rule rules out `Try::Tiny` and `Exception::Class`. That is a justified deviation, not a finding.
- **Plain list return with no `wantarray`:** this matches every other enumerator in `TaskPath.pm`, so I'm not raising PBP 120.
- **Abstraction:** one shared walker after five partial copies is well past the rule of three (golang abstraction-design.md).

**Finding**

1. **The `num` field can come out wrong for directories whose names don't parse.**
   - **What the plan says:** D2 says `num` is "`parse_dirname` of the directory's own name, or `undef`". D3 admits names with no `parse_dirname` gate (FR2), so a name that fails to parse is a real case.
   - **Why that breaks:** on failure `parse_dirname` returns an empty list (`TaskPath.pm:815,824`), not `undef`. Written directly into the node hash, `num => parse_dirname($name)` or `num => (parse_dirname($name))[0]` gives an empty list for a name that doesn't parse. That shifts the hash pairs, so the node comes out corrupted with no warning.
   - **Source:** the list-versus-scalar context rules and the `return;` versus `return undef` list-context bug (PBP 119 and 124), in `/home/matt/analysis/perl-best-practices/best-practice-analysis/subroutines.md`.
   - **Fix:** have D2 state that the value is pulled out in list context first, e.g. `my ($num) = parse_dirname($name);`, and add a walker unit test that checks an unparseable admitted directory yields `num => undef` with its other fields intact.

```cwf-review
state: findings
summary: the walker node's num field is filled from parse_dirname, which returns an empty list rather than undef for an unparseable name; written directly into the node hash that shifts the fields, and the design admits such names, so it should require a list-context extraction and a test
```