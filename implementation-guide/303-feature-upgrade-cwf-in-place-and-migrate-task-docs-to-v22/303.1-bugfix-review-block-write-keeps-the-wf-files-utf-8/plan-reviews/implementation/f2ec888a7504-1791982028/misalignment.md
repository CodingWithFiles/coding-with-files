<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation   Task: 303.1
     Window start: f2ec888a7504b02deaf9acb5e4a1397537c56d2a   Run key: f2ec888a7504-1791982028
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Misalignment review: implementation plan for 303.1, first round**

**Inputs.** The prior-phase report is marked `Reviewer: misalignment`, so it is the right lens. Its one finding (a single generic `invalid-utf8` code in A6) has been fixed in c-: A6 now has four field-scoped codes, each with a stated outcome, and D13 names both tables in `alignment-review.md`. The alignment set has 18 entries, 0 dropped and 1 defect (`central-template-pool`, `applies-when-truncated`). That entry does not apply here because no template or phase set changes. Every path in the changeset is a plan file or an excluded plan-review file, so there was no code to apply the changeset rubric to.

**What checks out**
- `hash-updates.md`: `IO.pm` is registered and hashes are refreshed in each commit that changes a file (D15, §11).
- `perl.md`: the rule change is handled by D13 / Step 3.
- `tmp-paths.md`: the `tempdir` approach is unchanged from c-.
- `shell-hygiene.md`: the owner's `cwf-init` edit is given as a short command line.
- Task numbering and nesting: the sub-subtasks are numbered 303.1.1–303.1.3, and each plans its own d-.
- The Code Changes example matches c- Interface Design: `read_text` uses the four-slot return and `write_text` takes `mode => 'preserve'`.
- "~123 local helper subs" matches inventory §9a (97 generic plus 26 domain). c- D12 still says ~57, which is stale c- text and not a d- defect.

**Finding 1: the `- **Deletes**:` line leaves out most of the helpers D1 deletes, so the mechanical sweep misses their stray references.**
- **What is wrong:** the template says the line exists so `plan-mechanical-check` can sweep the repo for references to deleted symbols (`.cwf/templates/pool/d-implementation-plan.md.template:26-31`). The line lists nine names. It leaves out other helpers that D1 and inventory §1a/§1b retire under their current names:
  - `read_regular` / `_read_regular`
  - `_read_context_block`
  - `_read_bounded_text`
  - `_ledger_bytes`
  - `Backlog::_read_bytes`
  - `_git_line`
  - `git_check`
  - the moved `capture_cmd` / `run_quiet` (they leave `CWF::Common`)

  These still have live references. A `git grep -w` finds them in 22 files, including `t/common.t` (7), `t/plan-mechanical-check.t` and `t/security-review-module.t`. Tests of the old `Common` helpers are exactly what a "no forwarding stubs" move (D1) leaves stranded.
- **Where:** d-implementation-plan.md:40.
- **What to do:** add the D1 names that are unique to the deleted or moved definition. Leave out names that survive elsewhere (`_slurp`, `read_file`, `capture_git`), because they would grep as false positives, and say in one clause that they are left out on purpose.

**Finding 2: no step deletes the old helper copies, which leaves two copies of each primitive across a subtask boundary.**
- **What is wrong:**
  - Step 1 (303.1.1) builds every `CWF::IO` function, including `capture_cmd`, `run_quiet`, `append_text`, `read_bytes`/`read_text` (today's `read_regular`) and `write_bytes` (today's `atomic_write_text`).
  - The callers' import changes (inventory §1b, "import change only" list) only happen in Step 2 (303.1.2).
  - Step 3 removes only `check_perl5opt`.

  No step says when `Common::capture_cmd`/`run_quiet`/`_append_line`/`_read_regular` and `ArtefactHelpers::atomic_write_*`/`read_json_file`/`read_file_raw` are deleted. So from 303.1.1 until some unnamed point in 303.1.2, the repo has two copies of each primitive, each with its own tests. That is the parallel implementation D1 exists to prevent.
- **Where:** Steps 1–3, lines 46–74.
- **What to do:** pick one of these:
  1. Move the §1a helpers in 303.1.1, in the same commit as `IO.pm`. That means deleting the originals and applying the §1b import-only caller list, which is mechanical.
  2. Keep the window, but state it, and add a checkbox to Step 2 naming the commit that deletes the old copies and moves their tests (`t/common.t` among them).

**Finding 3 (minor): it is unclear whether `CWFTest::Fixtures` grows its own text/JSON layer over `CWF::IO`.**
- **What is wrong:** inventory §9a maps many test helpers to "read_text (Fixtures to export)", `read_json` and `write_json`, so Fixtures would gain re-exports or wrappers beyond its existing `write_file`/`read_file`. D12 says "Tests use the same module". Step 2 says only "Fixtures on read_bytes/write_bytes; … replaced by Fixtures imports".
- **Where:** d-implementation-plan.md:63–64.
- **What to do:** say that tests needing text or JSON import those functions from `CWF::IO` directly, and that Fixtures keeps only its byte helpers (and their scalar-`undef` contract, §9d). Otherwise Fixtures becomes a second facade over `CWF::IO`.

Relevant paths:
- /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/d-implementation-plan.md
- /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/c-design-plan.md
- /home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/site-inventory.md
- /home/matt/repo/coding-with-files/.cwf/templates/pool/d-implementation-plan.md.template

```cwf-review
state: findings
summary: the plan builds the new I/O module before any step deletes the old Common/ArtefactHelpers helpers it replaces, leaving two copies across a subtask boundary, and its declared-deletions list omits read_regular, _read_bounded_text, _git_line, git_check and others that still have live references in 22 files including tests
```