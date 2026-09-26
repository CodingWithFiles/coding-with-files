<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 286
     Plan revision: d4890a56646ae2a3f3da68e4e675d9aa27630567   Run key: d4890a56646a-1790437163
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 resolve's caller type: applied — a well-formed recorded type wins and is returned; it is read in recorded_phase_set's single read.
- 2 glossary: applied — the layout entry and the two-part recorded phase set entry are added to FR10.

**Misalignment review: Task 286 requirements plan, round 3** (`/home/matt/repo/coding-with-files/implementation-guide/286-bugfix-recorded-phase-sets-self-contained/b-requirements-plan.md`)

**Last round's findings, checked against the file as it stands now**
- The `plan-round-resolve` precedents have been applied. NFR3 names `capture_source_path`'s `--follow`/`--reverse` trap and `repo_is_shallow`, and requires a test that fails when the lookup comes back empty.
- The glossary gap has been applied. FR10 now adds a `version vocabulary` entry, with D-A's residual.

**What this round adds.** The uncommitted edit makes the record two-part. It adds the recorded type (the `**Task**: <num> (<type>)` header), adds FR1a (backfill of that header by `record-phase-sets`) and adds D-H. My findings concern how that new part fits the existing code.

**Findings**

1. **FR1's "recorded type wins" rule conflicts with the type contract `CWF::TaskLayout::resolve` already has, and the plan does not mention it.**
   - `resolve($task_dir, $task_type)` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/TaskLayout.pm:130-168`) takes an optional caller-supplied type.
   - Its comment says this is deliberate. Enumerator-driven callers pass the type from the directory name, and re-deriving it inside `resolve` would "invent a disagreement" between `resolve` and its callers.
   - FR1 now makes the recorded header type authoritative. Every enumerator caller passes the directory type, so either the caller's type or the header's type has to lose.
   - `resolve` also returns `type =>` to its consumers. If the recorded type is used, what they receive changes whenever the header and the directory name disagree.
   - Fix: FR1 should say which type wins when a caller supplies one, and whether the returned `type` becomes the recorded type. AC1 should include a caller-supplied-type case.
   - Related reuse point: the only reader of the record is `CWF::WorkflowFiles::recorded_phase_set` (`/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles.pm:627`), a bounded no-follow read limited to `## Task Reference`. The type header sits above that section, at line 2 of the template. The plan should say the type is read inside that same function and the same single read, not by a second parser. NFR1's "one plan-file read" already implies this, but no requirement states it.

2. **FR10's list of living docs to update misses the glossary entries the two-part record changes.**
   - FR10 updates the glossary's `recorded phase set` entry and adds `version vocabulary`. The current `recorded phase set` entry (`/home/matt/repo/coding-with-files/.cwf/docs/glossary.md:1028-1042`) defines the record as the `- **Phase Set**:` line alone. The plan's Terms section now defines it as that line plus the type header.
   - The `layout` entry (`glossary.md:1013-1026`) says the layout carries "the task type it was derived from", and that a directory name without a type makes it undeterminable. Under FR1 the type comes from the header first, and the directory name is only the fallback.
   - "Recorded type" is a new term in its own right.
   - Fix: FR10 should also cover the `layout` entry, and should define the record's two parts, including "recorded type", in the `recorded phase set` entry or in a new entry. `.cwf/docs/glossary.md` is the canonical terminology source.

**Checks that came out aligned**
- FR1a puts the header backfill in the existing migration `/home/matt/repo/coding-with-files/.cwf/scripts/migrations/record-phase-sets`, whose type comes from `CWF::TaskPath::task_type_of`. It does not create a new tool. It keeps that migration's existing default of reporting without writing, its `--write` flag and its rule of never overwriting.
- The directory-type fallback and the supported-type check reuse `task_type_of` and `supported_types()`.
- The history-derived type (FR4) and the reference-commit rule are unchanged from last round, which I found aligned.
- The Constraints section still cites `perl.md`, `git-path-output.md` and `hash-updates.md`. `record-phase-sets` is hash-recorded, so its entry must be refreshed; the `hash-updates.md` constraint covers that.

**Degradation notes**
- The alignment set shows `defects: 1`: the `applies-when` text for `central-template-pool` is truncated. Its summary and path were enough to check FR10.
- History for source `#1` was refused (path shape), and six cited sources were not supplied because the path cap was reached. Neither finding depends on them. I read `TaskLayout.pm`, `WorkflowFiles.pm`, `glossary.md` and `record-phase-sets` directly.
- The Grep tool was not available in this session, so I searched with `grep` through Bash.

```cwf-review
state: findings
summary: making the plan-doc type header authoritative clashes with TaskLayout::resolve taking the task type from its caller (always the directory type) and returning it to consumers; the glossary's layout and recorded-phase-set entries still define the record as the phase-set line alone
```