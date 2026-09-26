<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: design   Task: 286
     Plan revision: d01910026945391614699670c628a3fdaf41bbc3   Run key: d01910026945-1790434658
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 dangling links vs classify_entry: applied — the extra existence test is stated as a deliberate addition (the owner's "link to the pool").
- 2 shallow probe: applied — all three probes copied.
- 3 caller comments: applied — both headers are in D9.

**Misalignment review: Task 286 design plan, round 2** (`/home/matt/repo/coding-with-files/implementation-guide/286-bugfix-recorded-phase-sets-self-contained/c-design-plan.md`)

The prior-round marker names this lens (design, run `e02ad8e4b03c-1790431938`), and so does the requirements-phase marker. Both are handled:
- **Last round's finding** (`atomic_write_json`) is applied in D6.
- **Requirements round:** the `capture_source_path` `--follow`/`--reverse` trap is now cited in D3 and has a test. `repo_is_shallow` is cited in D5. `version vocabulary` has a glossary entry in D9.

I checked this round's new material against current code:
- `CWF::Validate::Templates::classify_entry` exists (Templates.pm:104). It dies on a readlink failure, as D1 says.
- Templates.pm:37 `use`s V21, so the runtime-`require` claim is correct.
- `phase_letter_of` works on derived names and `duplicate_phase_letters` takes raw entries (WorkflowFiles.pm:204, 236). D1's choice between them is correct.
- `template_phase_entries` is the looser reader D1 says it is.

On alignment conventions: `perl.md`, `git-path-output.md`, `hash-updates.md` and the glossary/central-template-pool entries are honoured.

**Findings**

1. **The V21 test in D9 expects `pool_linked_names` to drop "dangling links", but `classify_entry` accepts a dangling `../pool/<name>` link.**
   - `classify_entry` compares only the readlink string with `../pool/$name` (Templates.pm:152-190). The `-e` test runs only once that comparison has already failed, to choose a field name. A correctly spelled link to a missing pool file is accepted.
   - D1 says the function keeps "only the entries that `classify_entry` accepts" and that this "is not a third copy" of the rule. So either the test fails, or `pool_linked_names` gains its own existence check, which diverges from the shared rule the design says it reuses.
   - Fix: either drop "dangling links" from the D9 test and state that a dangling pool link still counts toward the vocabulary, or state the extra `-e` as a deliberate addition beyond `classify_entry` and say why.

2. **D5 calls the shallow probe "the same query as `repo_is_shallow`" but specifies a weaker one.**
   - `plan-round-resolve:953-958` treats three probes as shallow: `--is-shallow-repository`, plus the `.git/shallow` and `.git/info/grafts` marker files. They cover an older git and the grafts route, and its comment explains that the check "fails toward declaring less".
   - D5 keeps only the one `capture_git` call. Where the probe misses, the check trusts truncated history and misdates tasks rather than reporting `shallow`.
   - Fix: copy all three probes, still small enough to copy rather than extract, or say why the marker files are dropped.

3. **The comments that list who uses the shared rule are not in D9's update list.**
   - Two comments list callers: `phase_entry_name`'s header ("Scope, so this comment survives a grep", WorkflowFiles.pm:129-135) and `classify_entry`'s header (Templates.pm:96-103, which names the copier as the second caller).
   - V21 becomes a third caller of `classify_entry`, and a second, stricter reader beside `template_phase_entries`.
   - Fix: add both comment updates to D9. The comments exist so that a grep finds every consumer.

**Degradation notes**
- The alignment set shows `defects: 1` (`central-template-pool`'s `applies-when` is truncated). Its summary and path were enough to check D9.
- 12 of the 20 cited source histories were not supplied: the path cap, and paths not yet tracked. None of the findings depends on them. I checked current code directly.

```cwf-review
state: findings
summary: the vocabulary reader claims to reuse the shared template-symlink rule, yet its test expects dangling pool links dropped, which that rule accepts; the shallow-clone probe cites plan-round-resolve's but omits its shallow and grafts marker-file checks; the shared-rule caller comments are not scheduled for update
```