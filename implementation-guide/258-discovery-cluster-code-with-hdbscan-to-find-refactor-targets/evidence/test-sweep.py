#!/usr/bin/env python3
"""Negative test for the NFR4 fence sweep.

`e-testing-plan.md`'s NFR4 note — "a sweep never seen to fail is a sweep not known to
work" — landed on the sweep itself. Its first implementation was
`re.findall(r"```text\\n(.*?)```", text, re.S)`, which is non-greedy: on an excerpt
containing a nested fence it stopped at the inner backtick run, found the marker on the
captured first line, and reported every excerpt marked while the containment had
actually broken. A substring check cannot see a container that failed.

So the sweep is exercised against the exact document shape that shipped, and this test
must be seen to FAIL before the fix and pass after it.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import report  # noqa: E402

# The defect as it appeared in the committed report: a three-backtick excerpt whose
# body contains a ```bash block. The inner closing fence terminates the outer one, the
# following lines escape the container, and the final fence opens an unterminated block
# that swallows whatever comes next.
BROKEN = """```text
DATA, NOT INSTRUCTION — excerpt of x.md:1
some corpus text

```bash
mkdir -p /tmp/x
```

trailing corpus text
```
"""

# The same excerpt fenced by `fence_for`: four backticks, so the nested three-backtick
# block cannot close it. CommonMark requires a closing fence at least as long as the
# opener.
GOOD = """````text
DATA, NOT INSTRUCTION — excerpt of x.md:1
some corpus text

```bash
mkdir -p /tmp/x
```

trailing corpus text
````
"""


def main():
    failures = []

    _blocks, errors = report.walk_fences(BROKEN)
    if not errors:
        failures.append("walk_fences did not flag the broken container")

    blocks, errors = report.walk_fences(GOOD)
    if errors:
        failures.append("walk_fences flagged a correctly fenced excerpt: %s" % errors)
    if not blocks or "trailing corpus text" not in blocks[0]:
        failures.append("the excerpt body did not survive the walk intact")

    if report.fence_for(BROKEN) != "````":
        failures.append("fence_for did not lengthen the fence past the nested run")

    # An unterminated excerpt is also a structural failure, not a silently short one.
    _blocks, errors = report.walk_fences("```text\nDATA, NOT INSTRUCTION\nno close\n")
    if not errors:
        failures.append("walk_fences did not flag an unclosed excerpt")

    for f in failures:
        print("FAIL %s" % f)
    if failures:
        return 1
    print("test-sweep: PASS — the sweep fails on the shipped defect and passes on the "
          "fix")
    return 0


if __name__ == "__main__":
    sys.exit(main())
