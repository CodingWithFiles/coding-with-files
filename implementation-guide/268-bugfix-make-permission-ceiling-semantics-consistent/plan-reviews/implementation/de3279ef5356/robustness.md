<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 268
     Plan revision: de3279ef5356480a95d9edb9503355164262d6b2   Run key: de3279ef5356
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 four edited files are read-only and Step 5's restore bullet excludes them by wording: applied, after verifying the modes directly (`ArtefactHelpers.pm` 444; `glossary.md`, `hash-updates.md`, `security-review.md` 400). The bullet now reads "every edited entry that carries a `permissions` key" and names the `.pm` exception and the three documents, with the reason the usual scripts-only rule does not cover this changeset.
- 2 D1 turns the tree red and no step clamps it: applied, and the count verified — exactly 12 of the 35 recorded-`0444` entries sit on disk at `444`, the other 23 already at `400`. Step 3 now runs `fix-security` immediately after D1 and states the expected repair count of 12, so a different number is a signal rather than noise.
- 3 three `cwf-apply-artefacts` call sites are unwrapped in a script with typed exit codes: applied — the `eval`/`log_error`/`$EXIT_PATH` wrapper is now required at all three, with the laydown-abort consequence stated, and the other two `'preserve'` sites are flagged for the same check.
- 4 the bite fixture has no standing form: applied — resolved to a standing negative assertion (`isnt`) on a deliberately `0666` fixture, so the bite stays pinned instead of being demonstrated once and discarded. The contradiction between the one-off and the committed artefact was real.
- 5 D7's grep scope pins the call sites but not the property making that scope sufficient: applied — widened to `.cwf/scripts` and `.cwf/lib`, with the `install.bash` comment mention allowed for.
- 6 state D1's scope against the test corpus: applied — D1 is scoped to `script-hashes.json`, and `t/validate-security.t`'s `0444`/`0666` fixtures are explicitly left alone as the suite's only multi-bit-excess coverage.
Verified against the tree, then assessed.

**Lens**: robustness · **Plan**: `/home/matt/repo/coding-with-files/implementation-guide/268-bugfix-make-permission-ceiling-semantics-consistent/d-implementation-plan.md` · **Type**: implementation

Prior lens review read; marker confirms robustness/design. All nine of its design-phase findings were applied and I re-verified the ones this plan carries: the fourth `_resolve_mode` branch is present (§ Code Changes), the D4 test-caller census is complete (`t/artefacthelpers.t:57,68`, `t/fence-convergence.t:394` — exactly the three stale sites), the local `assert_ceiling` placement holds, and the D3 quietness detector is in Step 2. None re-raised.

Independently confirmed: 35 `"permissions" : "0444"` entries (46 `0500`, 8 `0700`); five mode-less `atomic_write_text` callers (`cwf-apply-artefacts:438,512,736`, `cwf-claude-settings-merge:631`, `Backlog.pm:370`) plus `TaskState.pm:1528`, so D5's "six call sites" is right; `apply_exact_perms_or_die` has one call site (`cwf-manage:560`); the ceiling check at `Validate/Security.pm:120-133` is guarded by `defined $expected_perms`, so D3's `elsif` cannot fire on the no-permissions lib entries.

### Findings

**1. Four of the files this plan edits are on disk read-only, and Step 5's restore bullet excludes them by wording.** (§ Implementation Steps, Step 5, bullet 2)
`stat` says `.cwf/lib/CWF/ArtefactHelpers.pm` is `444` and `.cwf/docs/glossary.md`, `.cwf/docs/conventions/hash-updates.md`, `.cwf/docs/skills/security-review.md` are `400`. All four are edited (D4, D8) and all four carry a recorded `permissions` key. The bullet says "restore each edited hashed **script** to its recorded permissions" — none of these is a script, and the project's own standing rule scopes that instruction to "executable scripts/hooks only; `use`d lib `.pm` modules stay `0600`". `ArtefactHelpers.pm` is the one `.pm` in the manifest that carries a `permissions` value, so following the usual rule leaves it at `0600` against a recorded `0400` and `validate` flags excess `0200`. Restate the bullet as "every edited entry that carries a `permissions` key" and name `ArtefactHelpers.pm` as the `.pm` exception, plus the three `0400` docs.

**2. D1 turns the working tree red and no step clamps it; Step 5 asserts the end state without naming the operation that reaches it.** (§ Step 3 bullet 3, § Step 5 bullet 3)
12 of the 35 entries are on disk at `444` today — the ten `.claude/agents/*.md`, `.cwf/lib/CWF/ArtefactHelpers.pm`, `.cwf/templates/install/claude-md-preamble.md`. The moment D1 writes `0400`, each carries excess `0044` and `validate` fails. Step 1 requires a clean tree before starting and Step 5 requires a clean tree after, with nothing in between that clears it. Add an explicit `cwf-manage fix-security` immediately after D1 in Step 3, and state the expected pre-clamp violation count (12) so an exec run that sees a different number treats it as a signal rather than expected noise. Without the number this reads as "run fix-security until quiet", which is the smoothing posture this task exists to remove.

**3. D5 introduces a new fatal at three call sites that are not wrapped, in a script that otherwise returns typed exit codes.** (§ Files to Modify, `cwf-apply-artefacts`)
Lines 438, 512 and 736 call `atomic_write_text` bare. Every other `atomic_write_text` caller in `.cwf/scripts/command-helpers` uses `eval { ... ; 1 } or do { log_error(...); return ... }` (e.g. `plan-mechanical-check:144`, `security-review-changeset:578`). Under `'preserve'`, `_resolve_mode` now croaks on a symlink or non-regular destination — and `.gitignore`, `.gitattributes` and the `CLAUDE.md` container are precisely the paths a dotfile manager symlinks. `cwf-apply-artefacts` runs inside `cwf-manage update`'s laydown, so an uncaught croak aborts the update part-applied and bypasses the `$EXIT_OK/$EXIT_ABORT/$EXIT_PATH/$EXIT_INTERNAL` contract `main` and `install.bash` read. The design settled the *policy* (fatal, preserve-branch only); the plan needs to say the three sites get the surrounding `eval`/`log_error`/typed-return, and which code (`$EXIT_PATH` for a destination-shape refusal). Check `Backlog.pm:370` and `cwf-claude-settings-merge:631` for the same gap while there.

**4. The D2 bite fixture has no stated standing form, so the exec must either commit a red test or throw the only proof away.** (§ Step 2 bullet 1, § Supporting Changes)
Step 2 says `assert_ceiling` "must FAIL on it. Record the observed failure before proceeding" — a one-off. Supporting Changes lists "a bite fixture" as a committed change to `t/cwf-manage-fix-security.t` — a standing artefact. Both cannot hold: a committed fixture that makes `assert_ceiling` fail leaves `prove -r t/` red. Pick one and say so: either a standing negative assertion over the same expression (`isnt(file_perms($f) & ~$recorded & 07777, 0, ...)` on a deliberately `0666` fixture), which keeps the bite pinned, or an explicitly transient demonstration whose only record is `f-implementation-exec.md` with no committed artefact. As written, the most likely exec outcome is the fixture quietly disappearing — which is the "assertion never seen red" failure the bullet itself names.

**5. D7's detector is scoped to a grep over `cwf-manage`, which pins the call sites but not the property that makes that scope sufficient.** (§ Step 2 last bullet)
The grep is only complete because `apply_exact_perms_or_die` is a file-local sub in a script. If it is ever lifted into `.cwf/lib/CWF/`, out-of-file callers become possible and the single-file grep still passes green. Widen the grep to `.cwf/scripts` + `.cwf/lib` (`install.bash:308` mentions the name in a comment, so allow for that one non-call hit) — same cost, and it survives the refactor that would otherwise silently defeat it.

**6. Minor — D1's scope against the test corpus should be stated, or D8's invariant invites an over-sweep.** (§ Step 3 bullet 3, § Step 4)
`t/validate-security.t:130-192` builds fixtures with a recorded `0444` against on-disk `0666`; that is the only coverage of a *multi-bit* excess (`0222`) in the suite. D8 makes "no `0444` entry exists" an authoritative statement, and Step 3 calls D1 "mechanical". Say that D1 is scoped to `.cwf/security/script-hashes.json` and that the `t/validate-security.t` fixtures are deliberately left alone, so a mechanical sweep does not narrow that coverage to a single-bit case.

```cwf-review
lens: robustness
state: findings
```