<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Phase: requirements   Task: 303.1.4
     Window start: 2f351e175c4833fccfe2f4091c3a88da19c244ff   Run key: 2f351e175c48-1792240035
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

I reviewed the robustness of the 303.1.4 requirements plan at `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/303.1.4-chore-route-the-tests-io-through-cwfio/b-requirements-plan.md`. Last round's findings are all fixed, and I found four new ones.

**What I checked:** the current plan; last round's robustness report (it names this lens); and the changeset. The changeset holds only the plan file, so there was no code to apply the changeset rubric to. In `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/PerlConventions.pm` I read `validate`, `_walk`, `_check_file`, `_check_calls`, `_exemption_tally`, the rule rows and the fix messages. I also listed the tracked files under `t/` and searched for `package` lines that the widened "is this Perl" check would newly admit. None of the plan-source history files was needed. The owner decisions are taken as given.

**Last round's findings are fixed:**
- The widened `package` check (owner decision 3) gets the `t/lib` modules scanned.
- The test now applies the shebang-or-`package` check itself.
- Spawns cannot be exempted.
- AC4's list is now the control for shell use, not the scanner.
- Non-TAP scripts have their own list.
- "TAP test" is defined.
- The presence check is judged on code, not comments.
- The merged table keeps the `.cwf/` entries' own unused and ambiguous checks, because the product roots are still walked.

The widened check admits no new file under the product roots in this repository. Only the six `t/lib` modules and two `.t` files match it.

**Findings**

1. **FR1 and FR3 conflict over the messages, and FR2 rules out the obvious fix. (R1, R2)**
   - FR1 fails "with the scanner's messages". FR3 requires the unused and over-matching messages for a `t/lib` entry to point at the `t/lib` table.
   - The scanner hardcodes `PerlConventions.pm` in the `_exemption_tally` text (`:902`, `:918-919`). The `io_boundary` hint also says "add it to %IO_BYTES_EXEMPT in PerlConventions.pm" (`:518`), which is wrong advice for a `t/` site.
   - Changing that wording is a `.cwf/` change. FR2 permits only the widened check and FR6.
   - Fix: say which way it goes. Either the FR1 test rewrites the advice for any `t/` path, or FR2 permits a general change that has the scanner name the table an entry came from. The second is a scope call for the owner.

2. **FR1 lists which violation kinds fail the test, so a scanner rule added later would not apply to `t/`. (R1)**
   - Every rule row that `_check_calls` runs applies to every checked file. Today only `no_shell_spawn` and `io_boundary` have such rows (`:491`, `:510`).
   - A row added later would report on `t/` files, but FR1's list would let it through unnoticed.
   - Fix: fail on every violation except `init_script` under `t/`, the one exclusion FR5 justifies.

3. **"Untracked files under `t/` are not counted" has no mechanism, and the walk sees them. (R1)**
   - `_walk` uses File::Find over the filesystem, not `git ls-files` (`:625-648`). A leftover Perl file, or an unreadable untracked directory, under `t/` therefore produces violations.
   - Fix: FR1 should say the test filters violations to the tracked set. That filter needs a path-prefix match so an `unreadable` report on a directory holding tracked files is kept, not dropped. AC1's "an untracked file does not fail it" then checks the filter.

4. **AC1's seeded cases do not say where they are planted. (R1, NFR5)**
   - The seeds are a raw `open`, a `t/lib` file with neither shebang nor `package` line, and an unreadable tracked file.
   - Planted in the live checkout, a crash mid-test leaves the working tree changed. A `chmod 000` seed also reads fine when run as root.
   - Fix: say the seeds are planted in a temp copy of the tree (as `CWFTest::ValidateTree::build_tree` does), and that the unreadable case skips when the effective UID is 0.

**Minor:** FR2 says validate's result is unchanged in any install. The widened check changes that for an install that has a shebang-less file with a non-`CWF::` `package` line under `.cwf/lib`, `.cwf/scripts` or the githooks root. AC2's install-shaped tree only covers `t/`. Either state that limit or add such a file to AC2's tree.

The rest is sound for robustness:
- The scanner still fails closed.
- `t/lib` keys must be paths under `t/`, so they cannot override product entries.
- AC7 and AC8 guard against conversions that stop testing anything.
- AC9 keeps the suite green at every commit, with the FR1 test added last.
- TC-16 works on a temp copy of the installer.

```cwf-review
state: findings
summary: the test's messages must point at the t/lib table but the scanner hardcodes PerlConventions.pm and the plan allows no scanner change for it; the test fails only on listed violation kinds, so a later scanner rule would pass t/ unchecked; how untracked files under t/ are excluded is unspecified though the walk finds them; seeded failure cases do not say they run in a temp tree
```