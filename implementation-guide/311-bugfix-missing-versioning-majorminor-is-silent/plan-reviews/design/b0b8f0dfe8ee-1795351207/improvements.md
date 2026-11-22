<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: design   Task: 311
     Window start: b0b8f0dfe8ee46d6a30dadb59d223156b3552bbf   Run key: b0b8f0dfe8ee-1795351207
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — the per-process config cache is dropped; only the emit-once latch has process scope.
- improvements-2: applied — no sink/note parameters; the hook sets local $SIG{__WARN__} inside _preserve_at_capture's eval, which also routes base_path_checked's rejected-value warning to the log.

**Improvements review: design plan, Task 311 (round 1)**

Prior context: I read `a-task-plan.md` and `b-requirements-plan.md` in full. The prior-phase improvements report (`plan-reviews/requirements/8aafa49b3fe3-1795350775/improvements.md`) carries the improvements marker. Its one finding (drop FR3c/AC3b) was applied in b-, and c- does not bring it back. `prior_round_lens_review`: none, because this is the first round. I read the head of the changeset file (context block plus the b- diff). The window has no code paths in scope. I did not open the `plan_source_history` artefacts because my assessment did not turn on them. The three paths refused as "path shape" did not block anything this lens needed.

**What I checked against the code**
- `CWF::Versioning`: `read_config`, `trunk_ref`, `base_path_checked`, `next_version` and `bump_to` (`.cwf/lib/CWF/Versioning.pm`).
- `CWF::ReportPreserve::preserved_run_dir` and `_task_tree_name` (`:163`, `:577`).
- `CWF::ReviewCapture::_preserve_at_capture` (`:488`).
- `CWF::Common::version_cmp`, `parse_semver` and `printable`, which all exist.
- The `cwf-version-*` helpers.

D1 (one reader beside the existing ladders), D2 (one shared `major_minor` rule) and D4 are the smaller option. D5's new helper is justified: there is no existing tag-listing code, and a `--seed` mode on `cwf-version-next` would mix two jobs. D7's decision to leave `load_config` unchanged is sound. Two parts are more than the design needs.

## Findings

1. **The per-process config cache is an extra part that brings an aliasing hazard (R3)**
   - **Where:** D1 (`project_config` "cached per process per path") and Data Flow step 1.
   - **What is wrong:** "Once per process" (FR3/D3) needs only a once-flag for the emitted line, not a cached config. NFR1 says performance does not matter here. The versioning helpers already pass `$cfg` along explicitly (`cwf-version-bump:43-45`). The cache also hands every caller the same hashref. `bump_to` edits that hashref in place (`$cfg->{versioning}{last_released} = $version`, `Versioning.pm:361`), and `cwf-version-seed` will add `versioning` to it. Any later read in the same process would then return the edited, unwritten object rather than the file as it is on disk. That is a new failure mode, and nothing asks for it.
   - **What to do:** Drop the cache. Keep a module-level "already warned" flag for the FR3 line. Where one process reads the config twice (`security-review-changeset` `declared_rules` and `config_max_lines`), the flag already keeps it to one line.
   - **Trade-off:** You lose one extra file read per extra caller, which NFR1 says costs nothing. You gain no shared mutable state and no cache-invalidation question for d- and e- to test.

2. **The `sink` plumbing through three APIs could be one `local $SIG{__WARN__}` in the hook (R3)**
   - **Where:** D3 (the `sink => $cb` parameter on `project_config`, the `note => $cb` option on `preserved_run_dir`, passed through to `_task_tree_name`) and D4 (`base_path_checked` gaining `sink`). Also the Interface Design entries for those functions.
   - **What is wrong:** The only caller that wants anything other than the default `warn` is the review-capture hook. Validate does not use the sink, and every other consumer uses `warn`. Yet the design adds a callback parameter to three public interfaces to serve that one caller. There is an existing gap too: `base_path_checked`'s "rejected" warning already `warn`s from inside the hook's `preserved_run_dir` call, and it will keep doing so unless every path also threads the sink.
   - **What to do:** Leave `project_config`, `base_path_checked` and `preserved_run_dir` emitting through `warn`, and add no `sink` or `note` parameters. In `CWF::ReviewCapture::_preserve_at_capture` (`:491`), put `local $SIG{__WARN__} = sub { diag(...) }` inside the existing `eval`. That sends every warning from the preserve path to the capture log. The pattern is already established in the repo: `review-report-preserve:108`, `cwf-record-reviewers:39`, `cwf-record-finding-resolution:57`, `cwf-markdown-reader:123`. `ReportPreserve`'s never-prints contract is unchanged, because it still only `warn`s through code it calls, as it does today.
   - **Trade-off:** The handler is dynamically scoped, so it also catches unrelated Perl warnings raised in that call and logs them. For a hook whose stderr must stay quiet, that is arguably the right result. Against that, you get three fewer interface changes, fewer test fixtures, and no future warning path that forgets to thread the sink. Keep the explicit sink only if d- finds a caller that needs different sinks for different warnings in the same dynamic scope. I found none.

```cwf-review
state: findings
findings: 2
summary: the per-process config cache is unneeded since a once-flag suffices and it shares a hashref that bump_to and the seed mutate; the sink callback threaded through three APIs could be one local warn handler in the capture hook
```