<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: implementation   Task: 283.1
     Plan revision: b2e5b7b98b338b4b1b628e9fddb913cc5563489a   Run key: b2e5b7b98b33-1790326832
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 dest exception keyed on unread `kind`: applied — c A4: `@INVENTORY` strategy in `cwf-apply-artefacts`, `id`+`kind` together in `Security.pm`; refusal case in e.
- 2 reuse points unnamed: applied — `verified_paths`, `compute_file_sha256`, `_sha256`, `atomic_write_text` named in Steps 3, 5, 6.
- 3 uncallable control-byte strip: applied — the exact `s/[\x00-\x1f\x7f]/?/g` form named, matching `_diag_path`.
- 4 new test file duplicates helpers: rejected — every hooks case needs a real git repo, which the existing file's `build_installed` does not make; the new file shares nothing substantive, and the reason is stated in d.
- 5 cwf-init SKILL.md not recorded: applied — hedge dropped.

Misalignment review of the 283.1 implementation plan, `d-implementation-plan.md`

**What I checked**
- **Predecessor input.** Its marker names the misalignment lens, but it reviewed the design plan, not this file. The design applied all four of its findings, and this plan carries them through: `kind: hooks-dispatch`, the source-hash gate (tested in Step 6), the design-alignment §1 rows, and `capture_git`.
- **Alignment set.** 18 entries with 1 defect: `central-template-pool` has a truncated applies-when, and this plan does not touch the template pool. The entries that apply are hash-updates, perl, design-alignment, git-path-output, shell-hygiene and standing-requirements. I also applied the dead-code plan-time heuristics.
- **Code at HEAD.** 17 of the 25 cited paths were not supplied, so I read the code directly: `Security.pm` (the prefix mirrors, `validate`, `verified_paths`, `_sha256`, `_check_path_allowlist`), `cwf-apply-artefacts` (`@INVENTORY`, `%STRATEGY`, the path check at L250-270, `find_entry`, the logging subs, the control-byte strip at L145), the manifest, `t/cwf-apply-artefacts.t` and `Fixtures.pm`. I did not need the source-history artefacts.

**What the plan reuses correctly:** `create_git_repo`, `capture_git`, `log_info`/`log_warn`, `$EXIT_PATH`, `_violation`, the mirrored allowlists, the `<name>.d/` naming pattern, and the hash-updates process.

**Findings**

1. **The `.githooks/` dest exception is keyed on a field nothing reads (Files to Modify; Step 2; Code Changes).**
   - The plan allows the `.githooks/` dest when the manifest entry's `kind` is `hooks-dispatch`, in both mirrors.
   - At HEAD nothing reads `kind`: there is no reference in `cwf-apply-artefacts`, `Security.pm` or `ArtefactHelpers.pm`. `cwf-apply-artefacts` picks the writer from `@INVENTORY` by `id` (`find_entry`, L913-927).
   - So the field that authorises the dest is not the field that picks the writer. A manifest entry such as `cwf-rules-bundle` that declares `kind: hooks-dispatch` and `dest: .githooks/` passes both allowlists and is then written by `tree-replace`. That breaks E4's "for the `hooks-dispatch` strategy only".
   - This follows from my own earlier finding 1, which recommended `kind` for schema consistency. It did not foresee `kind` taking on an allowlist role.
   - Fix: in `cwf-apply-artefacts`, look up the exception through the `@INVENTORY` strategy for the entry's `id`. In `Security.pm`, which has no inventory, require `id` = `git-hooks` and `kind` = `hooks-dispatch` together. Add a test where a non-hooks id declares `kind: hooks-dispatch` with a `.githooks/` dest and is refused in both mirrors.

2. **Steps 3, 5 and 6 drop reuse points the design fixed.** The implementation plan is what f-exec follows, and each of these is only implied by "per E3/E4":
   - **Step 3** says "a per-part verification" but does not name `CWF::Validate::Security::verified_paths` (on the decoded `script-hashes.json`) or `CWF::ArtefactHelpers::compute_file_sha256`, as E3 does.
   - **Step 5** should say it reuses `Security.pm`'s own `_sha256` and its section walk, not a second manifest parse.
   - **Step 6** does not name `atomic_write_text` with explicit modes, which E4 requires.
   - Name them in the steps.

3. **"The existing control-byte strip" (Step 6) is not something you can call.** In `cwf-apply-artefacts` it is one inline regex at L145, replacing control bytes with `?` to match the private `CWF::TaskPath::_diag_path`. Other modules do it differently: `ReviewCapture.pm` substitutes a space and `Validate/Templates.pm` writes `\xNN` escapes. Name the exact form, the `?` substitution matching `_diag_path`, so a sixth variant is not introduced.

4. **Minor, R3: the new install test file duplicates the existing test helpers.** Step 1 says to "reuse the shape" of `build_source`, `build_installed` and `run_helper` from `t/cwf-apply-artefacts.t` (299 lines) in a new `t/cwf-apply-artefacts-hooks.t`. That means copying them. Add the hooks cases to the existing file, or say why a separate file is needed.

5. **Minor: `.claude/skills/cwf-init/SKILL.md` is not in `script-hashes.json`.** It has no entry today, so the plan's "if recorded" hedge is settled. Drop it. `cwf-apply-artefacts`, `install-manifest.json` and `Security.pm` are recorded, as the plan says.

```cwf-review
state: findings
summary: .githooks dest exception keyed on manifest kind, which nothing reads while @INVENTORY id picks the writer, so another strategy could write hooks; plan also leaves unnamed the design's reuse points (verified_paths, compute_file_sha256, atomic_write_text) and names an uncallable control-byte strip
```