# Resolve tasks under repo paths with whitespace - Implementation Plan
**Task**: 271 (bugfix)

## Task Reference
- **Task ID**: internal-271
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/271-resolve-tasks-under-repo-paths-with-whitespace
- **Template Version**: 2.1
- **Review Anchor**: 0c0acaba57f024ba4ee6518f1c34ba6bb7c04eab
- **Reviewers launched**: security,best-practice,improvements,robustness,misalignment

## Goal
Carry out the design: two shared enumeration functions in `CWF::TaskPath`, the
call sites that use them, the `bsd_glob` conversion at the one site that keeps
pattern expansion, a validator rule, and the fixture work that keeps the class
reachable.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Measurements taken in this phase

Three more premises measured rather than reasoned about. Scripts at
`<scratch>/task-271/probe4.pl`, `probe5.pl`.

**M5 — the narrow rule pattern misses the paren-less call forms.** `\bglob\s*\(`
matches `glob(...)` and `File::Glob::glob(` but **not** `glob "$dir/*"`,
`glob $pat`, or `glob '...'`. The wider `(?<!\w)glob\s*[("'\$]` matches all four
and still excludes `bsd_glob(` and `File::Glob::bsd_glob(` — the lookbehind
does the same job the `\b` did. It also matches a hypothetical
`$self->glob()`; no such method exists in the scan roots.

**M6 — `bsd_glob`'s default flags are a mutable package global that happens to
be correct today.** `$File::Glob::DEFAULT_FLAGS == GLOB_CSH == 11904`, and
`GLOB_QUOTE`, `GLOB_BRACE` and `GLOB_TILDE` are all set in it. So the backslash
quoting D9 depends on *does* work by default — but the value is process-wide
package state any importer can mutate, so the flags are pinned explicitly.
`GLOB_BRACE`/`GLOB_TILDE` being on is also the answer to "which closed set does
`quote_glob` escape": `{`, `}` and `~` stay in it.

**M7 — the previous draft's code sample did not compile.** `if (!opendir(my $dh,
$dir)) { ... }` scopes `$dh` to the `if` statement, so the `readdir($dh)` after
it is `Global symbol "$dh" requires explicit package name` under `use strict`.
The sample below is the corrected form.

## Two consequences that change the design's stated plan

**The validator exemption set is empty.** D8 designed a site-scoped exemption
for `glob_quoted`. Adopting `bsd_glob` there (D9) makes it unnecessary: no form
of the rule pattern matches `bsd_glob(`. **But removing the entry removes the
place D9's invariant was recorded**, so the invariant moves to the corrected
`glob_quoted` header comment, which must state all four parts: that this site
deliberately globs, that the rule does not reach it, that safety rests on the
leaf being a literal in this file, and what would oblige a re-review.

**`sanitise_label` is not lifted.** D7 proposed lifting it into a shared module.
It is the wrong helper: it truncates at `$FIELD_CAP` (200) with a marker and
substitutes `(unnamed)` for an empty result — record-field semantics for
`alignment-resolve`'s output format. Inside a `croak` those are actively wrong,
because NFR2 requires the refusal to *name the offending path* and a helper that
may silently truncate it or replace it with `(unnamed)` defeats that. Making it
fit means parameterising the cap and the fallback — more code than either caller
needs, for two call sites, under the Rule of Three. Instead: a private
`_diag_path` in `CWF::TaskPath` that forces one line and strips
`[\x00-\x1f\x7f]`, with no cap and no fallback. `alignment-resolve:343` stays
where it is. **No new `.cwf/` module is created**, so nothing needs *adding* to
`script-hashes.json` — only rehashing.

## Files to Modify

### Primary Changes
- `.cwf/lib/CWF/TaskPath.pm` — add `list_task_dirs` and `list_md_files` (D2, D4,
  D5, D6) and the private `_diag_path`; add `use Errno ();`; convert sites 1–6
  and `next_task_num` (D12); remove the `-d` half of the `enumerate_tasks`
  pre-gate at `:230`; remove `build_glob` (D3); change the `resolve_any` refusal
  reason for a whitespace-bearing slug (D13); correct the now-stale invariant
  comments at `:145-147` and `:224`, which justify themselves by naming `glob`.
- `.cwf/lib/CWF/Validate/PerlConventions.pm` — add the `glob_enumeration` rule
  row; rename `@PHASE_SET_RULES` (three references, all in this file) to a
  topic-neutral name and update the walker comment at `:350`.
- `.cwf/scripts/command-helpers/status-aggregator-v2.1` — sites 9, 10 via the
  shared functions; add the two names to the existing `use CWF::TaskPath`.
- `.cwf/scripts/command-helpers/status-aggregator-v2.0` — sites 7, 8, same.
- `.cwf/scripts/command-helpers/cwf-apply-artefacts` — sites 11, 12 in place.
- `.cwf/scripts/command-helpers/alignment-resolve` — `glob_quoted` uses
  `File::Glob::bsd_glob` with pinned flags; `quote_glob`'s blocklist becomes the
  closed metacharacter set; header comment rewritten per the note above.
- `.cwf/scripts/command-helpers/context-inheritance-v2.0`,
  `.cwf/scripts/command-helpers/context-inheritance-v2.1` — drop `build_glob`
  from the import list. **Mandatory, not tidying**: an `@EXPORT_OK` import of a
  deleted name dies at load.
- `.cwf/lib/CWF/Validate/Consistency.pm` (D14) — `_collect_nodes` uses
  `list_task_dirs`, `_build_node` uses `list_md_files`; the `-l` refusal and the
  recursion move caller-side; three trap levels; the `-d` pre-gate at `:103`
  replaced. Add both names to the existing `use CWF::TaskPath` at `:24`.
- `.cwf/scripts/migrations/migrate-v2.1-file-order` (D15) — `:40`'s unquoted
  backtick call replaced with a list-form pipe open (the line that actually
  breaks under a whitespace path, and an NFR4 violation); `:62` uses
  `list_md_files`; new `use CWF::TaskPath qw(list_md_files);`.

### Supporting Changes
- `t/lib/CWFTest/Fixtures.pm` — the character-class fixture helper (D10);
  `create_git_repo` calls `CWF::Common::run_quiet` (already exported) rather
  than a hand-rolled list-form `system`.
- `t/taskpath.t` — delete the `build_glob` subtest (`:143`) and its import
  (`:21`); rewrite the whitespace case (`:364-376`) onto the new helper.
- `docs/conventions/perl.md` — the prose statement of the rule (D8).
- `.cwf/security/script-hashes.json` — rehash every `.cwf/` file above.
- `BACKLOG.md`, `CHANGELOG.md` — retire the sweep entry; add the follow-ups.

- **Deletes**: build_glob

## Implementation Steps

### Step 1: Baseline, fixtures, and failing tests
- [ ] **Capture the `Benchmark::cmpthese` baseline first** — `enumerate_tasks`
      over the live `implementation-guide/` tree, written to
      `g-testing-exec.md`. It cannot be taken once Step 3 lands, which is why it
      is here and not in the measurement step.
- [ ] Add the character-class helper to `t/lib/CWFTest/Fixtures.pm`, covering
      space, tab, `[`, `]`, `{`, `}`, `\`, `*`, `?` (D10).
- [ ] Build the `*`/`?` cases **discriminating**: a base named `a*c` with a
      sibling `abc` the expansion would also reach.
- [ ] Point `create_git_repo` at `CWF::Common::run_quiet`. Each call keeps its
      failure test and, on failure, emits a diagnostic naming the failing git
      subcommand and the decoded status — `$?`, via `POSIX::WEXITSTATUS`, **not**
      `$!`, which is meaningless after a child process. Six silent `return
      undef`s is the same indistinguishability defect this task exists to fix,
      in the fixture meant to prove the fix.
- [ ] Add the failing tests: enumeration under each class member, the ordering
      fixture (fixed expected sequence), and the unreadable-directory case.
- [ ] The `chmod 000` fixture restores its mode in an `END`/guard block, not
      inline — a die between `chmod` and restore leaves a directory temp-tree
      cleanup cannot remove, poisoning later runs. Skip when running as root.
- [ ] **Gate**: the tests must fail, and fail with a **wrong result set** — not
      `Undefined subroutine`. Drive them through `enumerate_tasks` /
      `resolve_num`, which already exist, so the observed failure is the
      assertion AC2 was strengthened for.

### Step 2: The two shared functions
- [ ] `list_task_dirs($dir, $saw_unparsed_ref)` and `list_md_files($dir)` in
      `CWF::TaskPath`, exported.
- [ ] **One return shape, for all nine call sites**: a flat sorted list of full
      paths. The `$saw_unparsed` signal is an **optional scalar-ref
      out-parameter**, supplied only by `next_task_num`. The design's Interface
      block offered `(@paths)` *and* `(\@paths, $saw)` with no discriminator;
      those are indistinguishable in list context, and forcing the pair on
      everyone makes eight callers destructure a shape they never use. It is
      still not a mode flag — the returned set does not change.
- [ ] `opendir` first, branch on `$!`: `ENOENT` → bare `return;`; any other
      errno → `croak`. Use the tree's idiom, `use Errno ();` plus `$!{ENOENT}`
      (`.cwf/lib/CWF/ArtefactHelpers.pm:106` states it outright), not `POSIX`.
- [ ] Do **not** gate on `-d` first: it is false both for ENOENT and for EACCES
      on an ancestor, which is the silent-empty-list defect returning.
- [ ] Skip dot-entries; `-d` / `-f` type test; `parse_dirname` / `\.md\z` name
      test; `sort` by basename with a comment naming M1 and its scope.
- [ ] Return via a named array, not `return sort {...} @entries;` — scalar
      context on a sort return is documented-undefined. Scalar context yields
      the count; absent-directory yields `undef` via bare `return;`.

### Step 3: Convert the call sites
- [ ] **Remove the `-d` half of `.cwf/lib/CWF/TaskPath.pm:230`**
      (`return () unless defined $base_dir && -d $base_dir;`). This is not a
      glob site, so a step scoped to "sites 1–6" would miss it — and leaving it
      short-circuits D4 at the most-used entry point, so an unreadable base
      directory still returns empty and `resolve_any` still reports
      `'cannot enumerate tasks (not in a CWF repo?)'`. Sweep the converted
      functions for any other `-d`/`-e` pre-gate that would swallow the signal
      before it is raised.
- [ ] Sites 1–6. Site 1 filters with `eq`; site 4 keeps its `get_parent` check
      and drops the glob prefix.
- [ ] Sites 7–10 in the two status aggregators.
- [ ] Sites 11–12 in `cwf-apply-artefacts`: `readdir` returns bare names in
      filesystem order, so re-join to `"$dir/$name"` **before** the `-l`/`-f`
      guards, and **retain the `sort`** at `:820`. Losing that ordering is D5's
      defect class arriving outside D5's scope.
- [ ] Site 13: `bsd_glob` in `alignment-resolve`, with flags **pinned
      explicitly** (`GLOB_QUOTE|GLOB_BRACE|GLOB_TILDE|GLOB_NOMAGIC|GLOB_ALPHASORT`)
      rather than inherited from `$File::Glob::DEFAULT_FLAGS`, which is
      process-wide package state (M6). `quote_glob` escapes the closed set,
      which includes `{`, `}` and `~` because brace and tilde expansion stay on.
- [ ] Rewrite the `glob_quoted` header comment to carry the four-part invariant.
- [ ] Remove `build_glob` and its `@EXPORT_OK` entry; drop the name from both
      `context-inheritance` imports.

### Step 4: `next_task_num`, and the fail-closed signal it depends on
This step is separate from Step 3 because two distinct regressions live here,
both of which turn a refusal into a task-number allocation.

- [ ] **Define `$saw_unparsed` exactly, and state the guard that replaces
      `$saw_subdir`.** They are different predicates: `$saw_subdir`
      (`.cwf/lib/CWF/TaskPath.pm:839`) is set by *any* entry passing `-d`,
      parsed or not, whereas "entries seen, none recognised" is narrower. A base
      holding only directories that parse but are skipped by
      `next if defined $entry_parent` (`:847`) sets `$saw_subdir` today and
      would clear `$saw_unparsed` tomorrow — flipping a fail-closed `undef` into
      an allocation of `1`. Count over post-dot-skip entries passing `-d`, before
      the parse test, and keep the guard's selected set identical.
- [ ] **Preserve fail-closed for an absent scan directory.** Today
      `opendir(...) or return undef` at `:833` stops the caller on *every*
      failure, ENOENT included. D4 makes ENOENT an empty list, which would give
      `$max == 0` and a returned `"1"` — exactly the "plausible small integer
      consumed as an allocation" the comment at `:824-832` exists to prevent.
      `next_task_num` needs an explicit existence check before the call; the
      fail-closed direction is the same either way, so a `-d $scan_dir` guard is
      acceptable **here** specifically.
- [ ] Preserve the `undef`-means-stop contract across D4's croak.
- [ ] Pin both with a test constructing the discriminating tree (directories
      present, none allocatable) rather than relying on `prove -r t/` passing.

### Step 4b: The two consumers outside `CWF::TaskPath` (D14, D15)
Separate from Step 3 because the validator conversion carries failure modes the
other call sites do not. **Four of five reviewers independently found the same
defect in the first version of this step** — see the full-path bullet below; it
is the one that would have shipped a validator printing `OK` for a tree it never
opened.

**The functions return full paths. Both new call sites hold bare names.**
- [ ] `.cwf/lib/CWF/Validate/Consistency.pm:57` (`my $file = "$path/$md";`) and
      `.cwf/scripts/migrations/migrate-v2.1-file-order:66`/`:79`
      (`"$task_dir/$file"`) **drop their re-join** — a literal swap yields
      `$path/$path/x.md`. Neither failure is loud: `extract_field` returns
      `'Unknown'` for an unopenable file, so every `**Task**` mismatch, branch
      and status vanishes and the validator reports zero violations; the
      migration falls through to "not v2.1 format - skipping migration" and
      exits 0. Step 3 states the mirror-image adaptation for sites 11–12; this
      is the same care in the opposite direction.
- [ ] `_build_node`'s `-f` filter is subsumed by `list_md_files` and goes.
      `$dir_name` and the bare `$md` stay wherever violation text wants a name
      rather than a path.

**Errors: one trap, and a stated split.**
- [ ] **Delete** `.cwf/lib/CWF/Validate/Consistency.pm:103`'s
      `return () unless -d $ig_dir;` outright — do not replace it with an
      `opendir` probe. A probe re-opens two lines before `list_task_dirs` opens
      the same directory, reproducing a check the library now owns and buying a
      TOCTOU gap for nothing. Leave `.cwf/lib/CWF/Validate/Workflow.pm:47`
      alone — out of scope, recorded as a follow-up.
- [ ] **`validate` wraps its top-level `_collect_nodes` call (`:106`)**: a croak
      there is **fatal**, per the design's Error propagation section — no answer
      about `implementation-guide/` is correct if it cannot be read. This is the
      level that keeps the base-directory failure fatal now that the pre-gate is
      gone; it is load-bearing, not tidying.
- [ ] **`_collect_nodes` wraps its loop body once** — one block `eval` covering
      the `_build_node` call *and* the recursive call, with
      `if (my $err = $@)` per Step 6. `_build_node` has exactly one caller, so
      this single trap catches every croak the conversion introduces below the
      top: a child's own `list_task_dirs` croak surfaces through the parent's
      eval around the recursion. Two nested wraps and an `undef`-contract
      restoration are not needed. The croak names `$dir`, so the message still
      identifies the directory precisely.
- [ ] **Do not** try to map D4's empty-on-ENOENT case back to `undef`. It cannot
      be done from list context — `()` arrives for both "directory vanished" and
      "no `.md` files" — and the obvious attempt (`return undef unless @md`)
      makes `:91`'s `next unless $node` skip the **recursion** too, so a real
      task directory holding subtasks but no `.md` of its own drops out of the
      validator entirely. That is a coverage hole bought for contract tidiness.
      Record instead: an ENOENT-empty list yields a node with no `.md` files,
      which is inert downstream (`branch` undef, `active` 0, `complete` 0).
- [ ] A trapped failure is **emitted as a violation** — not a `warn`, and the
      previous version's "or at minimum a `warn`" escape hatch is withdrawn.
      `CWF::Validate::Consistency::validate` is one term of `@all_violations` at
      `.cwf/scripts/cwf-manage:639`, so only a violation reaches the exit code;
      a warn leaves `validate: OK` printing and every machine consumer seeing
      green over a subtree that was never read. `cwf-manage:649-653` already
      settles this exact question for a sibling gate, in writing. Use the
      `_violation` shape (`.cwf/lib/CWF/Validate/Consistency.pm:166-176` —
      `category`, `field`, `actual`, `expected`, `fix` are all mandatory) so the
      new test can assert on it.

**Symlink containment: a filter on the call, not a placement rule.**
- [ ] Write it as `my @dirs = grep { !-l $_ } list_task_dirs($dir);` — at the
      call, not as `next if -l $dir;` inside the loop. Same selected set
      (`list_task_dirs` applies a link-following `-d`, so a symlink-to-directory
      is returned then filtered and a symlink-to-file never appears), and there
      is then **no position for the filter to be in**. The previous version made
      containment an ordering invariant an implementer could silently violate;
      this removes the hazard instead of documenting it.
- [ ] Update the comment at `.cwf/lib/CWF/Validate/Consistency.pm:76-77`. It
      records "skipped BEFORE the `-d` test (which stat-follows)", which the
      conversion falsifies — the `-d` now happens inside `list_task_dirs`. The
      new basis: the stat follows the link but nothing under it is opened or
      read, and the `grep` is what keeps traversal inside
      `implementation-guide/`. Same treatment the plan already requires for the
      stale comments at `.cwf/lib/CWF/TaskPath.pm:145-147` and `:224`.

**Diagnostics: the exported clamp, not the private helper.**
- [ ] Validator-emitted text uses **`CWF::TaskLayout::clamp_name`**, not
      `_diag_path`. `_diag_path` is private to `CWF::TaskPath` and has no
      export, so the previous version's instruction was unimplementable without
      either reaching across a package boundary or dropping the filter.
      `clamp_name` is **exported deliberately** for this case — its header at
      `.cwf/lib/CWF/TaskLayout.pm:58-70` says so, and names "the second
      consumer" as the reason. `CWF::Validate::Consistency` is that consumer.
- [ ] The policies differ and the stricter one wins for validator output:
      `clamp_name` **never echoes** a name that fails (returns `undef`; the
      caller reports by count and class), where `_diag_path` strips and prints.
      `.cwf/lib/CWF/Validate/Workflow.pm:101,107` is the shape to match. So the
      trap reports the unreadable task directory **by name through
      `clamp_name`**, falling back to count-and-class if it fails.
      `_diag_path` stays private to `CWF::TaskPath`'s own `croak`, which names a
      *path* and so could not pass `clamp_name`'s charset anyway.

**D15 — and the line in that file that is actually broken.**
- [ ] **Fix `.cwf/scripts/migrations/migrate-v2.1-file-order:40` first**:
      `` `$resolver_path $task_path 2>&1` `` interpolates a `find_git_root()`-derived
      path into backticks unquoted, so under `/home/u/my repo` the script dies
      *there* and never reaches `:62`. D15's own rationale — "broken for exactly
      the users this task exists to unblock" — is an argument about this line,
      not about `:62`, which involves no shell and already works under
      whitespace. It is also a straight NFR4 violation. Replace with a list-form
      pipe open: `open my $ph, '-|', $resolver_path, $task_path`.
- [ ] Then `:62` uses `list_md_files` — a pure NFR3 dedup, and it should be
      described as one.
- [ ] Add `use CWF::TaskPath qw(list_md_files);`. This is a **new** module
      dependency, not "one more name on an existing import" — that argument
      covers the aggregators and `Consistency.pm` and is false here.
      `use lib "$FindBin::Bin/../../lib"` at `:15-16` already resolves to
      `.cwf/lib`, so the mechanics work.
- [ ] Correct the previous version's claim that "its `opendir ... or die` stays
      a die": `list_md_files` owns the `opendir`, so `:61` is deleted and there
      is no `or die` to keep. Per Step 6, this top-level script traps the croak
      and exits non-zero with its own `ERROR: …` diagnostic rather than letting
      a library `die` reach the user. ENOENT is already near-unreachable behind
      the `-d $task_dir` check at `:51`.

**Verification.**
- [ ] Run `t/validate-consistency.t` **before and after**. TC-R5 pins the
      violation set and order — the discriminator is that its violation set is
      **non-empty**, since the full-path defect above drives it to zero. TC-S1
      pins symlink containment.
- [ ] **Extend TC-S1's fixture with a nested task-grammar directory** (e.g.
      `1.9.1-feature-inner` with a mismatched `**Task**:`) under the outside
      target. As it stands the target holds one `.md` and no subdirectory, so
      TC-S1 pins only the `_build_node` half: an implementation that filtered
      correctly for the node but recursed unconditionally would walk into the
      link target, find nothing, and leave TC-S1 green. The existing assertion
      regex needs no change.
- [ ] Add the unreadable-task-directory case: `validate()` reports on the rest
      of the tree **and** emits a violation for the directory it could not read.
- [ ] Add a minimal test for `migrate-v2.1-file-order`'s `.md` discovery —
      `grep -rn` over `t/` returns no reference to that script today, so both
      the full-path defect and the `:40` fix would otherwise land with nothing
      asserting either. `cwf-manage validate` checks its hash, not its
      behaviour.

### Step 5: Diagnostics — a bounded census
- [ ] D13: a whitespace-bearing slug is still refused by `resolve_any`'s screen,
      with a reason naming the slug and the cause. **The screen is not widened.**
      This message carries user-supplied text and goes through `_diag_path`.
- [ ] **The census is bounded to the seven files this task converts**
      (`TaskPath.pm`, both status aggregators, `cwf-apply-artefacts`,
      `alignment-resolve`, `Consistency.pm`, `migrate-v2.1-file-order`), found by
      `warn|croak|die|print STDERR` over them. An unbounded "every diagnostic on
      the converted path" cannot be marked done. `Consistency.pm`'s existing
      violation messages are **examined and dispositioned unchanged**: naming
      the file and quoting the recorded `**Task**` value is a violation record's
      function, TC-R5 pins their content, and filtering them would be a
      behaviour change this task has no requirement for. The only new sink there
      is Step 4b's trap report, which goes through `clamp_name`.
- [ ] `.cwf/lib/CWF/TaskPath.pm:458` (`warn "WARNING: Version mismatch in
      $full_path"`) interpolates `detect_format`'s **argument**, not a
      `readdir`-derived entry — which is the shape D7 declares safe. **No filter
      needed there**; the previous draft named it in error.
- [ ] `resolve_num`'s ancestor-walk diagnostic reports **`$ancestor_num` under
      `$base_dir`**, not the derived path. The loop already holds both, and
      `$ancestor_num` is `normalize`d and `validate`d digits-and-dots — so the
      message identifies the failing level exactly and contains no
      filesystem-derived byte. This removes D7's stated residual rather than
      filtering it.
- [ ] The two new sinks Step 2 and Step 6 create — the `croak` and the
      per-directory report — name the caller-supplied `$dir`; where that `$dir`
      is itself derived from a parent `readdir`, it goes through `_diag_path`.

### Step 6: Error propagation
- [ ] The trap boundary covers **every call reachable from `resolve`**, not just
      `enumerate_tasks`: `list_md_files` sits inside `detect_format`, which
      `resolve` calls for every task and which helpers call outside any
      recursion.
- [ ] Catching idiom, stated once: block `eval` with an immediate lexical
      capture — `if (my $err = $@) { … }`. Native `try`/`catch` needs a Perl
      version this project cannot assume and `Try::Tiny` is non-core, so the
      lexical capture is the available defence against `$@` clobbering.
- [ ] The per-directory report is a `warn` to **stderr**, never a value folded
      into the returned task list — otherwise a partial result is
      indistinguishable from a complete one for a caller reading stdout. That is
      the silent-empty-list defect in a new shape.
- [ ] Base-directory failure is fatal; a descendant failure is reported and the
      scan continues; helper top levels trap and exit non-zero with a
      diagnostic, not an uncaught `die`.

### Step 7: The validator rule
- [ ] Add the `glob_enumeration` row, scoped to the existing `@SCAN_ROOTS`
      (`.cwf/scripts`, `.cwf/lib/CWF`) — do **not** widen them, and do **not**
      touch `@GRANDFATHERED`, documented as the `-z` rule's alone.
- [ ] Pattern `(?<!\w)glob\s*[("'\$]`, not `\bglob\s*\(`: M5 measured that the
      narrow form misses `glob "$dir/*"`, `glob $pat` and `glob '...'`, which
      are the most natural ways to reintroduce the defect the rule is the only
      defence against. Comments and POD are stripped before matching
      (`.cwf/lib/CWF/Validate/PerlConventions.pm:323,431`), so the wider form is
      affordable.
- [ ] **The row's `actual`/`expected`/`fix` strings must not themselves contain
      a matching call form.** `PerlConventions.pm` is inside its own scan roots,
      and the exemption set is empty, so a message written as "replace `glob(`…"
      makes the file violate the rule it defines. Row 1's comment at `:155-158`
      records this exact trap and is the precedent to follow.
- [ ] Record in the row's comment that the rule cannot reliably match the `<…>`
      glob form, which is lexically ambiguous with `readline`. None exists in
      the scan roots today. Same limitation shape the `-z` rule already carries.
- [ ] Write the prose rule into `docs/conventions/perl.md`.

### Step 8: Measurement
- [ ] Re-run `cmpthese` after Step 3 and compare against the Step 1 baseline
      using D11's 3× criterion.
- [ ] If breached, memoise the base-directory read within a single
      `enumerate_tasks` call — and re-run the **same** harness with and without
      it rather than adopting it on the assumption it helps.

### Step 9: Integrity and records
- [ ] `prove -r t/` green, including `t/subtask-gate.t`, `t/taskpath.t` and
      `t/validate-consistency.t`.
- [ ] **Reconcile Table B against a re-run of the stated scan**, not against the
      table's previous version. Two successive versions lost rows the scan had
      already produced; comparing the table to itself is what allowed it.
- [ ] Rehash every changed `.cwf/` file; restore each script's **recorded**
      permissions (a ceiling, not a floor).
- [ ] `cwf-manage validate` clean.
- [ ] Retire the `glob()` sweep BACKLOG entry via `backlog-manager retire
      --task=271`; add the D6/D9/D13 follow-ups.

## Code Changes

The ENOENT branch, given once because it is the part most likely to be copied
and the previous draft's version did not compile (M7):

### Before
```perl
for my $dir (glob("$base_dir/*-*-*")) {
    my $dirname = basename($dir);
    my ($num, $type, $slug) = parse_dirname($dirname);
    next unless defined $num;
    ...
}
```

### After
```perl
# opendir FIRST and branch on the errno: -d is false both for ENOENT and for
# EACCES on an ANCESTOR component, so gating on it hands back the silent empty
# list this task exists to remove. Errno/%! is the idiom used elsewhere here.
opendir(my $dh, $dir) or do {
    return if $!{ENOENT};                 # absent is legitimately empty
    croak "[CWF] TaskPath: cannot read " . _diag_path($dir) . ": $!";
};
```

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Plan Review — implementation (round 1, superseded — evidence only)

Round 1 reviewed revision `b477766df55c31b2155b04536bd323dcc970dc80` under run key
`b477766df55c`. Its five reports are retained at
`implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/implementation/b477766df55c/`
and every finding was applied. **State lines are stripped to prose deliberately**
— two blocks carrying live states would leave the file with two rounds claiming
to be current, and `plan-round-resolve` reads the last one.

Round 1 outcomes, as prose: all five lenses reported findings — the non-compiling
code sample and the two-shape return (best-practice); the census gaps, the
`bsd_glob` flag global and the paren-less rule pattern (security); the
`sanitise_label` misfit and the unbounded census (improvements); the
`next_task_num` inversion, the `$saw_unparsed` predicate drift and the surviving
`:230` pre-gate (robustness); the private-helper destination, `run_quiet` and the
self-matching rule row (misalignment).

## Plan Review — implementation

Plan revision reviewed: `7ace98744cf9dd9da4032be8096b9c9a277dffa7`
Run key: `7ace98744cf9`

### Security Review

**State**: findings

Summary: the new validator conversion re-joins a directory prefix onto values the shared function now returns as full paths, so every consistency file read fails open and the run prints a clean bill of health for a tree it never opened; the path sanitiser the same step mandates is private to another module with no export; and the symlink fixture named as the enforcement point has no nested directory, so it pins only half the required filter position

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/implementation/7ace98744cf9/security.md`

### Best-Practice Review

**State**: findings

Summary: the two newly-converted callers still hold bare directory-entry names while the shared function now returns full paths, so their re-joined paths would resolve nowhere and the validator would report a clean tree; the absent-directory case the validator must detect is invisible in the list context it calls from; the migration script is told both to keep a die that the conversion deletes and to trap it, and no test anywhere exercises that script; and a failure on the top-level scan directory is given three conflicting dispositions

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/implementation/7ace98744cf9/best-practice.md`

### Improvements Review

**State**: findings

Summary: the new validator-conversion step buys tidiness with a coverage hole — mapping an empty file list to "skip" also skips recursion into a task directory that has subtasks but no markdown of its own, and the distinction it needs cannot be made in list context; its symlink refusal is specified as a placement invariant where a filter on the call would remove the hazard outright; two of its three error traps collapse into one; and the migration-script conversion changes the one line that already tolerates whitespace while leaving the unquoted shell call that does not

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/implementation/7ace98744cf9/improvements.md`

### Robustness Review

**State**: findings

Summary: the shared enumerator returns full paths but both new consumers index bare names and prefix them again, so a literal swap makes the consistency validator report zero violations and the migration silently skip; the trap's "or at minimum a warn" fallback keeps an unreadable subtree out of the exit code, which is the disposition cwf-manage already rejects in writing for a sibling gate

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/implementation/7ace98744cf9/robustness.md`

### Misalignment Review

**State**: findings

Summary: the new validator conversion routes diagnostics through a private helper of another module while an exported clamp with the opposite echo policy already serves the sibling validator, and the migration script gains an unstated new module dependency plus an unstated bare-name-to-full-path adaptation at both new call sites

Report: `implementation-guide/271-bugfix-resolve-tasks-under-repo-paths-with-whitespace/plan-reviews/implementation/7ace98744cf9/misalignment.md`

### Mechanical check

Three findings. Two `path-advisory` are the `path:line` citation form, which
`docs/conventions/cross-doc-references.md` requires and the checker cannot
resolve — accepted, same class as the design round.

The `[symbol]` finding lists live references to `build_glob`. Adjudicated: the
references in `.cwf/lib/CWF/TaskPath.pm` (3), both `context-inheritance` files
(1 each) and `t/taskpath.t` (3) are exactly what Step 3 removes and are named in
Files to Modify. The remainder are historical wf files from tasks 8, 33, 77, 96,
136, 166, 259 and 265, plus `BACKLOG.md` — committed records of past decisions,
which are not edited to reflect a later deletion.

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
All nine planned steps executed. Deviations, in the order they were found:

- **D13** (`resolve_any` diagnostic) was implemented echoing the offending atom, which
  TC-8 forbids. Corrected to name only the cause (`invalid identifier: contains
  whitespace`); TC-8 was widened to assert the non-echo property directly rather than
  matching a message.
- **D14/D15** grew: `migrate-v2.1-file-order` needed its dead `hierarchy-resolver`
  shell-out replaced with in-process `resolve_num`, plus a refusal to `rename` over an
  existing destination, plus a new test file — none of which the plan anticipated,
  because the plan assumed the script worked.
- **Step 7** (the validator rule) initially flagged `TaskPath.pm` itself, from a
  *trailing* comment the stripper deliberately leaves. Reworded rather than exempted.
- **Step 8** (measurement) recorded a 3.4× regression before the comparator fix and
  5.0× faster after.
- **Beyond the plan**: five `git log` backtick sites across both status aggregators
  converted to list-form pipe opens, closing a command-execution path this task's own
  fix made reachable.

Files changed are listed in `f-implementation-exec.md` § Files Changed.

## Lessons Learned
- **A plan step that says "convert site N" assumes site N currently works.** Two of the
  planned conversions were to code that was already broken for unrelated reasons — one
  dead (`migrate-v2.1-file-order`), one dangerous (the aggregator backticks). A census
  step should record whether each site is *exercised*, not only that it exists.
- **The census scoped to `glob` hid five hand-rolled `readdir` equivalents**, which is
  why the plan's site count was wrong. Enumerate by the question being asked, not by the
  function name being called.
- `git checkout --` in a mutation harness resets the live tree to HEAD and will discard
  uncommitted work after an `index.lock` collision. Mutate a scratch copy on `PERL5LIB`.
- Implementing an error path and its trap in separate steps is how they end up
  disagreeing; they are one change.
