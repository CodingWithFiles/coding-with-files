<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation   Task: 311
     Window start: 5e7df56b4d0de0bc65d10980579d092a6b8d0f8d   Run key: 5e7df56b4d0d-1795352660
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — the version.yml edit is dropped; versioning-standard.md's table is the one listing.

## Improvements review: d-implementation-plan.md (Task 311), round 1

**What I read:** a-, b- and c- plan files in full, and the changeset file in full. The changeset is the c- round-4 edits plus the new d- file. Its only code path is the plan file itself, so there was no FR4 code rubric to apply. I took `prior_round_lens_review` as `none: first round`. I did not read the source-history artefacts, because the current files answered every question I had. `cwf-version-seed` has no history because it is a new file. Out of 21 cited source paths, 13 were not supplied; none was needed for this lens.

**What I checked:**
- **Every D1–D7 edit maps to a design decision.** I found no file change the design does not need. The callers are already wired the way the plan assumes:
  - `Validate/Config.pm` already has `use CWF::Versioning ()`.
  - `cwf-apply-artefacts:465` already goes through `config_path($git_root)`.
  - `Versioning.pm:231`'s `eval { read_config() }` is the line Step 3 replaces.
- **The plan reuses rather than adds.**
  - `printable` replaces the hand-rolled strip at `Versioning.pm:298-302`.
  - The design's ladder replaces `trunk_ref`'s copy at `:105-114`, which deletes code.
  - `warn_nonwrite` (`ReviewCapture.pm:141`) is the existing "log and stderr" channel.
  - The seed copies `cwf-version-next`'s argument handling and the `for-each-ref` call from `checkpoints-branch-manager`.
- **The hook's scrub is not duplicated work.** `warn_nonwrite` writes `$msg` as it receives it, so the `local $SIG{__WARN__}` scrub is still needed.
- **Six steps for one 5.5 h bugfix is not over-split.** Each step is a commit that passes the suite and refreshes the hashes of the files it edits, which is what the hash constraint needs.

## Findings

1. **The `version.yml` comment line adds a third list of the helpers.**
   - **Where:** Supporting Changes, the `version.yml` bullet, and Step 6's first bullet.
   - **What is wrong:** `version.yml:11-15` comments on the helpers that read or write the version each release. Its line 17 already sends the reader to `versioning-standard.md` "for the full standard". That file's helper table gains the `cwf-version-seed` row in this plan (D6). `cwf-version-seed` runs once, at init. A third description of it adds a place to keep in step and adds nothing a reader of `version.yml` needs. No requirement asks for it: FR1a names `CWF-PROJECT-SPEC.md` and `versioning-standard.md` only.
   - **What to do:** drop the `version.yml` edit. The `versioning-standard.md` row stays the one listing.
   - **Trade-off:** `version.yml` would then name three of the four `cwf-version-*` helpers. That is acceptable, because its block covers the per-release flow and the seed is not part of it. Cost and benefit are both small. This is advisory.

Nothing else in the plan builds more than the design requires. One option I weighed and kept the plan's way: `derive_base_path` calling `project_config(root => $root)` instead of `project_config_at(config_path($root))`. They are equivalent, and neither is smaller.

```cwf-review
state: findings
findings: 1
summary: the implementation plan adds a version.yml comment describing the init-time seed helper, a third copy of a helper list that versioning-standard.md already owns and that no requirement asks for; drop it
```