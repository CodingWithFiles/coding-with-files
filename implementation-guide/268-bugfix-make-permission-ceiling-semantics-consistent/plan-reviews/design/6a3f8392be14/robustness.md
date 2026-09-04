<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: design   Task: 268
     Plan revision: 6a3f8392be143eb3940eecfb4014db69ee7ef169   Run key: 6a3f8392be14
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 change list omits the tests asserting the default: applied — D4 now carries a full change census (5 production + TaskState + 2 test callers + the inverted default assertion + 2 stale comments), and a Constraints bullet requires them to land together or the suite aborts rather than fails.
- 2 `'preserve'` has no branch for a non-regular, non-symlink destination: applied — fourth branch added, croaks.
- 3 D6's "exactly two writers" is wrong and discards a recorded exemption: applied — the census is corrected to four write boundaries, with the two copier writers exempt for the reason the requirements phase recorded. D6 is also reversed to rule `tool-check-seed` out.
- 4 shared assertion in a non-assertion module, and TC-8's file is not a consumer: applied — the assertion is now defined locally in `t/cwf-manage-fix-security.t`. The `Test::Builder::Level` point is recorded as one of the reasons.
- 5 D3's quietness invariant has no detector: applied — an acceptance now pins that a converged tree yields an empty accessor, and the missing-file interaction is stated.
- 6 symlink refusal is a new fatal with no stated disposition and overstated scope: applied — scoped to the preserve branch, `croak`, and `backlog-manager`'s caller-side check and its open `O_NOFOLLOW` follow-up are explicitly not discharged.
- 7 the stated rationale for the refusal is wrong: applied — corrected to "`lstat` reports `0777` on a symlink, so preserving would publish a world-writable file".
- 8 "silent in the normal case" is unscoped: applied — scoped to the two reference umasks, with the `0277` counter-example recorded.
- 9 D5/D6 give the same class of file two create modes: applied — resolved at source. `'preserve'`'s absent branch is now `0600` rather than `0666 & ~umask()`, so both layers create at `0600`.
## Report

**Lens**: robustness · **Plan**: `/home/matt/repo/coding-with-files/implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/c-design-plan.md` · **Type**: design

Prior lens review read; marker confirms robustness/requirements. All nine of its findings were applied at the requirements phase. One was applied there and then **dropped here** — finding 3 below.

Verified against the tree and holding up: the 35/46/8 recorded-mode counts and the D1 path breakdown (10 `.claude/agents`, 22 `.cwf/docs/*`, plus `.cwf/install-manifest.json`, one `.cwf/lib/CWF`, one `.cwf/templates/install`); the reachability table; `apply_exact_perms_or_die`'s single call site (`.cwf/scripts/cwf-manage:560`); the two `log_msg` precedents (`SectionRefs::unscanned_files`, `Workflow::off_set_files`); the five mode-less `atomic_write_text` callers; no hard-coded `0444` anywhere in `.cwf/scripts`, `.cwf/lib`, `scripts/install.bash` or the templates, so D1 is genuinely a one-file data change.

### Findings

**1. D4 makes `mode` required but the design's own change list omits the tests that assert the default.** (§ Key Decisions D4, § Component Overview)
`/home/matt/repo/coding-with-files/t/artefacthelpers.t:57-81` calls `atomic_write_json($path, {...})` and `atomic_write_text($path, "hello\n")` with no `mode` and asserts `is($perms, 0644, 'atomic_write_json sets default mode 0644')`. Under D4 those three subtests die rather than fail, which is a suite abort, not a red test. Component Overview lists `t/lib/CWFTest/Fixtures.pm` as the only test-side change. Add `t/artefacthelpers.t` and state the replacement: omitted `mode` → dies with a named message; that assertion is the only thing making D4's "the next caller cannot repeat this defect" enforceable. `t/fence-convergence.t:394` also references the `0644` default in a comment that becomes false.

**2. `'preserve'` has no branch for a destination that exists and is neither a regular file nor a symlink.** (§ D4, § Interface Design)
The spec enumerates exactly three cases: regular file, symlink, absent. A directory, FIFO, socket or device at the destination falls through with `$mode` undefined, and `chmod undef` on the temp file is a warning-plus-mode-0, not a refusal. Name the branch and make it a `die` alongside the symlink case — same reasoning, and it is one more `-f _` after the existing `lstat`.

**3. D6's "there are exactly two [writers]" is wrong, and it replaces an exemption the requirements phase had already recorded.** (§ D6)
`.cwf/lib/CWF/TemplateCopier/Core.pm:173` and `.cwf/scripts/command-helpers/template-copier-v2.1:720` each hand-roll `chmod 0600, $temp_file` before a rename — two further write boundaries, both of which widen a `0400` destination. My requirements-phase finding 4 was applied by exempting the CwF-owned hand-rolled writers *by name with the reason*; D6 discards that and asserts a count of two instead. The exemption is still correct (both write CwF-owned task-dir files), but D6's "the cluster ends at one entry or zero" rests on the count. Restate as: four write boundaries, two carry host-owned destinations and are ruled in, the two copier writers are CwF-owned and exempt for the recorded reason.

**4. D2 puts a `Test::More` assertion in a module that is not a test-assertion library, and the file that owns TC-8 does not consume it.** (§ D2, § Interface Design)
`t/lib/CWFTest/Fixtures.pm` does not `use Test::More` (it is `Exporter` + `File::Path` + `CWF::WorkflowFiles::V21`), and `t/cwf-manage-fix-security.t` — where TC-8 lives, at line 326, with its own local `file_perms` at line 132 — is not among Fixtures.pm's consumers. Two consequences to resolve: (a) `assert_ceiling` must set `local $Test::Builder::Level = $Test::Builder::Level + 1;` or every failure diagnostic reports a line inside Fixtures.pm rather than the calling `.t`, which degrades exactly the assertion this task exists to add; (b) the "four test files are about to want this assertion" claim names none of them — name them, or site the helper where the one real consumer already looks.

**5. D3's quietness invariant has no detector, only a prose constraint.** (§ D3, § Constraints)
"D1 and D3 land together" and "the report is silent in the normal case" are the argument for D3 being defensible at all, and nothing pins them. Add an acceptance: on a tree converged by `fix-security`, `under_permissive()` returns empty. Without it, a future recorded value carrying a g/o bit silently reintroduces the permanently non-empty report and no test goes red. Also state the interaction with the existing missing-file violation (`t/validate-security.t:98`) so an absent recorded path is not reported twice, once as a violation and once as drift.

**6. The `'preserve'` symlink refusal is a new fatal on a host-owned path, with no stated disposition and an overstated scope.** (§ D4)
It fires on `.gitignore`/`.gitattributes`/`CLAUDE.md`/`.claude/settings.json`/`BACKLOG.md` — all plausibly symlinked by a dotfile manager — and `cwf-apply-artefacts` runs inside `cwf-manage update`'s laydown, so the die aborts an update part-applied. State the disposition (fatal with the existing bootstrap hint, or skip-with-warning for the host-artefact case). Two further points the design should settle: `.cwf/scripts/command-helpers/backlog-manager:460-465` already refuses symlinks and its comment tracks an open follow-up to close the TOCTOU "properly with `O_NOFOLLOW` in the helper" — an `lstat`-then-rename check does **not** close that item, so say whether the caller-side checks stay; and Component Overview says the helper "owns the symlink refusal" while Interface Design only `lstat`s under `'preserve'`, leaving every `mode => 0600` caller unguarded. Pick one.

**7. D4's stated rationale for the symlink refusal is wrong in a way that matters if someone later re-derives it.** (§ D4)
"do not read through it … following a link would copy an arbitrary file's mode" — `lstat` does not follow, so the target's mode is never read. The actual harm is that `lstat` on a symlink yields `0777`, so preserving would publish a world-writable regular file. The decision is right; the sentence justifying it is not, and it is the sentence a future reader will use to decide whether the refusal can be relaxed.

**8. "Silent in the normal case" is scoped to two umasks that the design does not name at that point.** (§ D3)
Any umask masking owner-write (e.g. `0277`) leaves checkout at `0500` against the 8 recorded `0700` entries, so the drift report is non-empty by construction there. Harmless, but say so — "silent under the two reference umasks" rather than an unqualified claim, otherwise the first operator outside them reads a permanent report as a defect.

**9. Minor — D5 and D6 give the same class of file two different create modes without saying why.** (§ D5, § D6)
`cwf-claude-settings-merge` creating a non-existent `.claude/settings.json` under `'preserve'` lands `0666 & ~umask` = `0644` under `umask 0022`; `tool-check-seed`'s `$HOME`-layer create of the same class of file keeps a hard `0600` and D6 explicitly preserves that. AC5 only constrains the `umask 0077` arm, so both pass. Either state that the project-layer settings file is host-umask-governed by design, or make the create branch for settings-class destinations `0600` in both.

```cwf-review
lens: robustness
state: findings
```