<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: implementation   Task: 292
     Plan revision: c524176cc5f24e29432dff9f88da0b3c1ff49fb0   Run key: c524176cc5f2-1791030441
     Over cap: n/a
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- Harness injection detector fired on this report in the parent channel (pattern: settings-json), on its references to `.claude/settings.json`; bytes here are pre-neutralisation. No directive acted on.
- 1 Perl -w reads mode bits: applied — reproduced in this session (default -w "writable", filetest 'access' "not"); writability under `use filetest 'access'`; bind-mount case is a g-phase in-sandbox check for both twins.
- 2 absent .claude refuses fresh install: applied — nearest existing ancestor; "no .claude at all ⇒ empty" test.
- 3 twins differ on symlinks: applied — both refuse, tested.
- 4 bash check placement: applied — after git-root check and existing-install exit 3.
- 5 per-branch outcomes ambiguous: applied — outcome table; keep does not apply in the bootstrap branch; one subtest per row.
- 6 non-object parent key crashes: applied — ref checks on both parents, exit 2; test.

## Robustness review: Task 292 implementation plan

The predecessor report's marker names `robustness`. It reviewed the design phase. Its eight findings appear in this plan as applied: the cmd_update predicate runs before `$update_in_progress`, there is a parent-writable term, an undef pool version exits 1, `git add -f` is used, the marker rule is strict, and copier presence and legacy keys are handled. Finding 6 was partly accepted as a known limit, which I am not re-raising.

What I checked against the plan:
- `cmd_update` (`cwf-manage:475-598`) and `cmd_fix_security` (`:1356`).
- `install.bash` `check_prerequisites`, `install_copy` and `post_install`.
- `apply_embedded_block` and `_split_block` (`cwf-apply-artefacts:682-835`).
- `context-manager.d/version`, `template-copier-v2.1:277-303` and `Versioning.pm::base_path_checked`.

I also tested the D4 predicate directly in this session's sandbox. That test is the basis for finding 1. The source histories I was given weren't needed.

Two things check out:
- D2 is safe. `fix-security` returns 0 when it repairs something and exits 1 only for unfixable entries, so the `die` will not fire on an ordinary install.
- D6's `../../..` depth from `context-manager.d/` lands on `.cwf/`, which is correct.

1. **D4 (Step 1): the Perl predicate misses the read-only bind mount that D4 exists to catch.**
   - Step 1 says "`lstat`; exists ⇒ refuse if `!-w`". Perl's default `-w` (and `-w _` after `lstat`) checks only the file's mode bits. It does not ask the kernel, so it cannot see a read-only mount.
   - I ran it in this session's sandbox, where `.claude/settings.json` and `.claude/skills` are bind-mounted read-only (mode 600 and 700):
     - default `-w` reported writable for both;
     - with `use filetest 'access'` and `-w $path`, both were reported not writable;
     - bash `[[ -w ]]` was also not writable.
   - So the bash twin catches it, the Perl twin does not, and the planned `chmod 0400` tests pass either way.
   - Fix: use `lstat` only for the kind check, then test writability with `-w $path` under `use filetest 'access'` (that pragma cannot work on `_`).
   - Add a test that the Perl and bash twins agree, or note that a read-only mount can't be built unprivileged and leave that case to a g-phase manual check inside a sandboxed session.

2. **D4 (Steps 1 and 2): the "parent writable" rule refuses a fresh install in a repo with no `.claude/`.**
   - The bash shape is `parent="$(dirname -- "$t")"; [[ -w "$parent" ]]`. When `.claude` is absent, the parent of `.claude/skills`, `.claude/settings.json` and the others is the absent `.claude`, so `-w` is false and the install is refused.
   - Step 1's "resolved the same way" does not say to walk up to the nearest existing ancestor. `cwf-claude-settings-merge`, which passes `.claude/settings.json`, has the same flaw.
   - A repo with no `.claude/` is the common case for a first install.
   - Fix: when a target is absent, test the nearest existing ancestor; if that ancestor is not a directory, treat it as a kind mismatch. Add the case "no `.claude` at all ⇒ empty" to `t/artefacthelpers.t` and to the install.bash fresh-install test.

3. **D4: the two twins disagree on symlinks.**
   - Perl checks kind after `lstat`, so a symlinked `.claude/skills` or `.claude` (a dotfiles-managed setup) fails the `-d` test and is refused.
   - Bash `-d`/`-f` follow symlinks, so the same tree passes.
   - Fix: state one rule (follow, or refuse a symlink with a named reason), apply it in both twins, and add a symlink test case to each.

4. **D4 (Step 2): where the bash check sits is unspecified.**
   - The five paths are relative, so the check must run after the "must run from git root" check (`install.bash:72-76`).
   - It should also run after the existing-install exit 3, so that refusal stays as it is.
   - Name both orderings in the step.

5. **D3 (Step 4): the expected outcome for each manifest branch is ambiguous, and one test expectation contradicts today's code.**
   - "No sha ⇒ fall through to today's prompt path" is true only when an installed entry exists. In the bootstrap branch (no installed entry, `:741`), today's no-block behaviour is a silent insert, not a prompt.
   - So the test "entry without sha256 + no block ⇒ prompts" holds only for the installed-entry branch.
   - Applying `keep` "in both manifest branches" also changes the "no block + no installed entry (regression)" case. A user with `CWF_UPGRADE_RESOLVE=keep` exported would get no preamble at all on a first apply.
   - `=abort` and `=new` with no block and an installed entry silently insert, and nothing tests that.
   - Fix: write a small table covering installed entry or not, source sha or not, and `CWF_UPGRADE_RESOLVE` unset/keep/abort, with the expected result for each. Test every row. Decide explicitly whether `keep` applies in the bootstrap branch.

6. **D5 (Step 6): a parent key that is not an object crashes the copier instead of refusing.**
   - Reading `$config->{'directory-structure'}{'base-path'}` or `$config->{directory_structure}{base_path}` when the parent value is a string or array dies under strict refs (exit 255). That bypasses the planned `exit 2` refusal.
   - The existing line `:286` already has this hazard, and the plan adds a second read of the same kind.
   - `base_path_checked` guards against it with `ref $ds eq 'HASH'` (`Versioning.pm:149`).
   - Fix: check `ref` on both parent keys first and refuse a non-hash with `die_msg`. Add a test where `directory-structure` is set to a string.

```cwf-review
state: findings
summary: the Perl settings-writable check reads mode bits and passes a read-only sandbox bind mount the bash twin refuses; the parent-writable rule refuses a fresh install with no .claude dir; the twins differ on symlinks; marker-less insert outcomes per manifest branch and keep/abort are ambiguous; a non-object directory-structure crashes the copier
```