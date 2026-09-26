<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 286
     Review anchor: dc36c2e7994295f611aa9de88fa683871324e355   Run key: dc36c2e79942-1790440244
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 supported-type check copied: applied — one exported CWF::WorkflowFiles::is_supported_type (hash lookup).
- 2 error scrub duplicated: applied in cwf-manage (one _error_line); the module keeps its own, since the cwf-manage trap also covers a module that fails to load.
- 3 no-title by message text: applied — Refusal kind.
- 4 /a unevenly applied: applied to the replay header, R-status and ls-tree regexes.
- 5 six positional arguments: not applied — private helpers, every argument required.

I reviewed the implementation-exec changeset against the Perl best-practice sources in `/home/matt/analysis/perl-best-practices/best-practice-analysis/`. The code changes are in `CWF::PhaseSetHistory` (new), `TaskLayout`, `TaskState`, `WorkflowFiles`/`V21`, `Validate::Templates`/`Workflow`, `cwf-manage` and `record-phase-sets`. The claude-code sources had nothing the changeset diverges from; they are not about Perl, and the glossary and abstraction edits are reference text. The golang and postgres directories were readable but don't apply, since the changeset has no Go or SQL.

**Checked and consistent:**
- strict, warnings and utf8 are declared.
- Exceptions are caught with `eval {…; 1} or do { my $err = $@ … }` (184). Try::Tiny is not core, so this is right under the core-only constraint.
- The new TaskState writer throws with `croak` (176).
- Filehandles are braced, and the output handle is passed into `_approve_phase_set` rather than hard-wired (io 135, 136).
- The terminal check uses `-t STDIN && -t STDOUT` (io 138).
- Patterns are anchored with `\A`/`\z` (149, 150), and captures are read only after a confirmed match (161).
- Exports go through `@EXPORT_OK` only (223), and JSON::PP is core.
- New behaviour comes with tests (229, 232).
- I did not raise the many `return undef` returns (124). Every call site is scalar, and `static-analysis.md` records that policy as one teams commonly switch off.

**Findings** (advisory):

1. **The supported-type check is copied five times.** It appears in:
   - `PhaseSetHistory::_supported` and `TaskLayout::_supported`, which are identical;
   - `TaskState::task_type_header_set`;
   - the header selection in `record-phase-sets`;
   - `WorkflowFiles::pool_linked_names_from_dir`, where it decides whether `$type` may become a path component.

   This check decides whether a recorded type is trusted and what may reach a path. `modules.md` 220 says to centralise correctness- or security-critical code on its second use, not wait for the third. The obvious home is one exported predicate beside `supported_types()`. Each copy also tests membership with `grep` in boolean context, where `values-expressions.md` 50 prefers a hash lookup or `List::Util::any`.

2. **The first-line-plus-control-character scrub of error text is duplicated four more times.** The copies are `PhaseSetHistory::_first_line` and three places in `cwf-manage`: the `cmd_validate` trap, `_phase_set_lines`, and `_approve_phase_set`. `_phase_set_lines` re-scrubs a `detail` that `_first_line` has already cleaned. The same `modules.md` 220 reasoning applies, because this is output sanitisation. Earlier copies exist (`cwf-apply-artefacts` `_safe`, `TaskPath.pm`), so this extends a duplication that was already there rather than starting one.

3. **`record-phase-sets` `_write` spots the skip case by matching `$@ =~ /no-title/`.** That ties the migration to the wording of a `croak` in `CWF::TaskState` (`error-handling.md` 179/180: match on identity, not message text). If that message is reworded, the skip turns into "write failed" and the run stops. That fails safe, but it is a silent coupling across modules. A structured signal, or a no-title check before the write, would remove it.

4. **Regex `/a` is applied unevenly.** The `_replay` commit-line regex (`\s*\z`) and the `load_approvals` ls-tree regex (`(\w+)`) lack `/a`. Meanwhile the same module's `$NAME_RE` and the new `$TASK_HEADER_RE` use `/aa`, and their comment claims that discipline. `regular-expressions.md` asks for `/a` in parsers. Practical impact is nil: the SHA classes are explicit and `$kind` is then compared with `eq`. This is a consistency point only.

5. **Two new private helpers take six positional arguments:** `_classify_task($git_root, $base, $base_rel, $t, $replay, $memo)` and `_record_candidate_state(...)`. `subroutines.md` 116 suggests named arguments beyond about three. All the arguments are required and the helpers are private, so this is the weakest of the five.

```cwf-review
state: findings
summary: the supported-task-type allowlist check is copied five times and the error-text control-byte scrub four more times in the new code, and the migration detects its no-title skip by regex on another module's croak wording
```