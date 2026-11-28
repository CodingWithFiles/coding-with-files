<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 313.3
     Window start: 3a5d546a76ff494bbbba3e9cf00ec0d5815e33f4   Run key: 3a5d546a76ff-1795732400
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- step-back: yes — as improvements; reversal: none
- misalignment-1: applied — D2a: the resume check parses HEAD's committed manifest once the marker's HEAD matches and uses it for its dirty check and the rest of the run; no committed manifest fails closed; Data Flow 1 reordered (Correct)
- misalignment-2: applied — D2a: the installed manifest's bytes are read once, passed to validate_install_manifest_sha's content argument and parsed; the no-sha and no-manifest cases are stated (Correct)
- misalignment-3: applied — D1 takes the four directories from CWF::Upstream::source_pairs; the helper maps paths through the <src>:<dest> arguments it is given (Simple)

Misalignment review of `/home/matt/repo/coding-with-files/implementation-guide/313-bugfix-upgrade-path-fixes-for-the-last-20-release/313.3-bugfix-cwf-manage-update-upgrade-fixes/c-design-plan.md` (design, second round).

**Inputs**
- **Alignment set:** one defect: the `applies-when` of `central-template-pool` is truncated. That entry does not apply here. These entries apply, and the plan honours them:
  - `hash-updates.md`: the Constraints bullet now settles that `install.bash` is unregistered.
  - `shell-hygiene.md` and `git-path-output.md`: one-line commands, `-z`, `read -r -d ''`, and the NFR2 test.
  - `perl.md`, `design-alignment.md` and `standing-requirements.md`.
- **Prior round (misalignment, design, same run key):** I confirmed the marker names this lens. I checked each finding against the current file:
  - misalignment-1 is applied: D1 takes manifest content, and D2a parses the matchers once.
  - misalignment-2 is applied: the comment change is listed and the git-version note is in the Technology Stack.
  - misalignment-3 is applied: D4.3 says why it does not use `CWF::DirWalk::in_dir`.
- **Prior phase (requirements):** its single finding, about where the tool-check layers come from, is carried into D1 as a constant plus a drift test.
- **Source history:** only 2 of the 5 cited paths were supplied. I read the code these findings turn on at HEAD: `.cwf/scripts/cwf-manage` (lines 182–280, 386–410, 560–742), `.cwf/lib/CWF/Upstream.pm` and `t/upstream-pins.t`.

## Findings

1. **`dirty_records` has a second caller, `resuming_update`, which the design does not cover.**
   - **What is wrong:** D2 treats `dirty_records` only as the clean-tree filter. `resuming_update` (cwf-manage line 272) also calls it, to decide whether a stopped laydown is still on disk.
   - **Where it conflicts:** in Data Flow step 1, the resume check runs before "matchers parsed once (D2a)". D2a then picks which manifest to use from the resume result. So the filtered `dirty_records` needs matchers before D2a can say which copy to parse them from.
   - **Consequence:** the obvious way to implement this is to parse the on-disk manifest inside `resuming_update`. On a resume, that is the stopped laydown's copy, which is exactly what last round's misalignment-1 removed.
   - **Fix:** name the matcher source for this call. HEAD's manifest via `head_blob` fits, because a marker exists only when HEAD does. Alternatively, keep the resume check on the unfiltered records and say why. Then reorder Data Flow step 1 to match.

   Grade: Correct, important

2. **D2a reads the manifest a second time instead of using the content parameter `validate_install_manifest_sha` already has.**
   - **What is wrong:** `validate_install_manifest_sha($git_root, $vref, $committed)` already hashes caller-supplied content; the resume path uses that. For an ordinary update, D2a says the matchers are "read after `validate_install_manifest_sha` has checked it". That is a hash of the file followed by a separate read, so the bytes parsed are not necessarily the bytes hashed.
   - **The check may not run:** the function returns early when `.cwf/version` has no `cwf_install_manifest_sha` or the manifest file is absent. In that case "has checked it" is not true.
   - **Fix:** read the on-disk bytes once, pass them through the existing content parameter, and parse those same bytes. State what D2a does when the check is a no-op.

   Grade: Correct, minor

3. **The four-directory list and the map back to source paths already exist in `CWF::Upstream`.**
   - **What is wrong:** two places would hold their own copy:
     - D1 filters `gitignore-entries` lines that "start with one of the four directories".
     - D4.1 maps "a kept path … back to its source directory".
   - **What already exists:** `CWF::Upstream::source_pairs` and `source_of` (`.cwf/lib/CWF/Upstream.pm` lines 38–60). `t/upstream-pins.t` already pins them equal to `CWF_PAIRS` in `install.bash`. A fresh list inside `CWF::KeptPaths` would be one more copy of the list, outside that pin.
   - **Fix:** take the directories from `source_pairs` and the mapping from `source_of`. In the helper, use the `<src>:<dest>` arguments it is given. Say which one each step uses.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 3
summary: the resume check that decides whether a stopped laydown is on disk shares the new filtered dirty-records routine but runs before the matchers are chosen, inviting a read of the stopped laydown's manifest; also a second manifest read where the hash check already takes content, and a fresh copy of the four-directory list that CWF::Upstream already holds
```