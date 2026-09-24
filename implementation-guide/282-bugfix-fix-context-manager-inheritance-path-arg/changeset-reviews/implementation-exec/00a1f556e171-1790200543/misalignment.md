<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 282
     Review anchor: 00a1f556e1716147fa99c1174a82b9c917ed2405   Run key: 00a1f556e171-1790200543
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 second reader of the reason: applied — see best-practice 1.
- 2 dirname hand-built: applied — `format_dirname` (improvements 1).
- 3 type regex third copy: applied — the new copy is gone (improvements 2); the two pre-existing copies are untouched by this task.
- 4 glossary names a private constant: applied — the entry says 50 characters and where `SLUG_MAX_LEN` lives.
- 5 resolved BACKLOG entries still open: deferred to the retrospective as planned (retire Core, slug extractor, flexible identifiers for the trampolines, drop --destination; amend the lines that describe deleted code).

**Degradation:** the alignment set header shows `defects: 1`. The `applies-when` text of `central-template-pool` was truncated. The change edits all ten pool templates, so I treated that entry as applying and checked it anyway. Nothing was dropped (`dropped: 0`).

**What I checked and found conforming**
- **`.cwf/docs/conventions/hash-updates.md`:** every hashed file the diff modifies has its sha256 refreshed. The two deleted artefacts had their entries removed. The unhashed files (skills, `.claude/settings.json`, the pool templates) correctly carry no entry.
- **`.cwf/docs/abstractions/central-template-pool.md`:** the Task ID → Tracker ID rename is made once per pool file, and the stale v2.0-copier caveat is removed.
- **Reporting retired config keys:** `CWF::Validate::Config::obsolete_keys` copies the existing `CWF::Validate::Workflow::off_set_files` pattern exactly (a module list reset on each call, reported by `cwf-manage validate` and never a violation). This is reuse, not reinvention.
- **Identifier resolution:** helpers now go through `resolve_arg`/`resolve_any` instead of each doing its own `normalize`+`validate`+`resolve`. `VersionRouter` uses `resolve_any`. The branch comes from `format_branch`. The `parse_dirname` anchors were tightened rather than a second parser being added.
- **`docs/conventions/perl.md`:** no new `.cwf/` Perl files. The tests declare `use utf8;`, use core modules only, and use `POSIX::_exit` in the forked child.
- **`docs/conventions/design-alignment.md` §3 (rename audit):** outside `BACKLOG.md`/`CHANGELOG.md` there are no stale `parent_path`, `{{taskId}}`, `{task-id}`, `branch-naming-convention`, `<task-path>`, `TemplateCopier::Core` or `template-copier-v2.0` references. The only hits are tests asserting the old names are absent.
- **`/cwf-status` flag allowlist:** it matches the `CWF::Options` spec in `status-aggregator-v2.1`.

**Findings**

1. **The rule that `reason_class()` is the only reader of resolver reasons is broken in the same diff.** The new comment in `.cwf/lib/CWF/TaskPath.pm` says callers read the reason's leading word "through `reason_class()`… `reason_class` is the one reader." But `.cwf/scripts/command-helpers/status-aggregator-v2.0` and `status-aggregator-v2.1` each add `$err =~ /\Aambiguous\b/`. That matches the reason text directly and bypasses the classifier. It creates a second, duplicated reader of the reason words, which the new function exists to prevent. Fix by having `reason_class` return an `ambiguous` class (or add a TaskPath predicate), and call it from both aggregators.

2. **The directory name is still hand-built even though a shared formatter exists.** In `.cwf/scripts/command-helpers/template-copier-v2.1`, `parse_parameters` builds `$want = "$params{task_num}-$params{task_type}-$slug"`. The unchanged `construct_destination` builds the same string at line 248. `CWF::TaskPath::format_dirname` already produces exactly this. The diff moves the branch to its single producer, `format_branch`, but leaves the matching directory element as two inline copies in one file. The glossary's new `task-path` entry (`.cwf/docs/glossary.md`) defines the element shape and points to `CWF::TaskPath`'s form names, so the formatter is the named source. Use `format_dirname` at both sites.

3. **The task-type shape regex is copied a third time.** The new destination-refusal message inlines `/\A[a-z][a-z0-9-]{0,31}\z/`. The same regex is already in `validate_task_type` in the same file, and a comment there says `CWF::Backlog::_load_supported_types` carries it too. That makes three copies. Pull it into a shared predicate or constant.

4. **The glossary names a private constant as if it were shared.** The `slug` entry in `.cwf/docs/glossary.md` says a slug longer than `` `SLUG_MAX_LEN` (50) `` is refused. `SLUG_MAX_LEN` is a private `use constant` in `template-copier-v2.1:77`, and the entry doesn't say where it lives. The design-plan misalignment round raised the same point. Either say where it is defined or state just the limit.

5. **Backlog entries this change resolves are still open (advisory; may be meant for the retrospective).** The rename audit (`docs/conventions/design-alignment.md` §3) excludes only `implementation-guide/` from the walk. `BACKLOG.md:7426` ("CWF::TemplateCopier::Core is dead production code with a live test suite") is resolved by this diff. So are the lines that describe the deleted code as live: `:7455` (`template-copier-v2.0`'s looser pattern) and `:10589` (Core's branch derivation). None of them is closed or amended in the diff.

```cwf-review
state: findings
summary: status aggregators regex-match the resolver's 'ambiguous' reason directly despite the new one-reader classifier; copier hand-builds the task dir name instead of using format_dirname; type-shape regex now copied three times
```