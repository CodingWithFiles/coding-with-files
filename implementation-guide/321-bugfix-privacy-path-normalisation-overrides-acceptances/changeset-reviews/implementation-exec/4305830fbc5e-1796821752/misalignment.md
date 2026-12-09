<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 321
     Window start: 4305830fbc5ea3e4348a16562d1ae70e943be422   Run key: 4305830fbc5e-1796821752
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: no — the `-~` rule was a hand copy made by round 1's fix; sharing it is the whole remedy
- misalignment-1: applied — minor; `$DASHED_LEAD` is defined once and used at both sites (Correct)

## Misalignment review: implementation-exec (task 321, round 2)

**Alignment set is degraded.** The header shows `defects: 1`: the `applies-when` for `central-template-pool` (`.cwf/docs/abstractions/central-template-pool.md`) was cut short. This change touches no workflow template, type symlink or phase set, so I don't think that entry would have applied. Still, the set is knowingly incomplete. `dropped: 0`. No prior-round report was supplied, because that round had no findings for this lens.

**Entries that apply and were checked:**
- `.cwf/docs/conventions/hash-updates.md`: both hashed files edited here (`CWF::ReportPreserve`, `cwf-manage`) have their sha256 entries refreshed in the same change. They comply.
- `docs/conventions/perl.md`:
  - `keep_source_readable` probes the installed release through `CWF::IO::capture_cmd` in list form, so no shell is spawned.
  - Text goes through `encode_text`, `decode_text` and `display`.
  - Messages use the existing `log_msg "NOTE: …"` pattern.
  - Mixing imported and fully qualified `CWF::IO::` calls already happens in the file (`read_bytes` at line 326), so it is not a new divergence.
- `docs/conventions/design-alignment.md`: `home_entries` was renamed to `_home_entries`. A grep finds no caller outside `ReportPreserve.pm`, and it was never in `@EXPORT_OK`, so nothing else refers to the old name.
- `.cwf/docs/conventions/tmp-paths.md`: the tests use `File::Temp` `tempdir`, as other tests do.
- `docs/conventions/cross-doc-references.md`: `BACKLOG.md` is exempt.

**Reuse:**
- Folding the realpath closure into `_real` removes the duplicate that the improvements lens reported last round.
- The tests reuse `CWFTest::Fixtures` (`write_file`, `run_cmd`).
- The duplicated installer harness is now recorded as a BACKLOG entry, not left untracked.

**One new divergence.** It comes from the round-1 `-~` fix.

## Findings

1. **`source_form` copies the normaliser's dashed-home boundary rule instead of sharing it**

   The new check, `.cwf/lib/CWF/ReportPreserve.pm:187`, uses the leading boundary `(?:\A|(?<![$NAME])|(?<=cwf))` before `-~`. Its comment says it marks `-~` only "where the normaliser writes it". That rule already exists inside `normalise_paths` at line 220: `(?:\G|(?<![$NAME])|(?<=cwf))` for the `dashed-home` kind.

   The two copies have to stay identical. If the normaliser's lead changes (say, another CwF name prefix next to `cwf`) and `source_form` is not changed with it, the normaliser will write `-~` in a place the reader reads as `other`. The unresolvable value is then accepted instead of refused, which is the writer/reader disagreement this task exists to remove.

   The module already keeps shared spellings in file-scope constants (`$DASHED_HOME_FORM`, `$NAME`, `$AGENT_BASE_RE`). Putting the shared part, `(?<![$NAME])|(?<=cwf)`, in one constant used at both sites would follow that pattern. Doing so costs nothing.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: the new -~ placeholder check in source_form re-types the normaliser's dashed-home boundary rule instead of sharing a module constant, so the two can drift and let a normaliser-written -~ through as an ordinary source
```