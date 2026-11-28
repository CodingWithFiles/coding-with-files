<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: design   Task: 313
     Window start: b9bc117ba02cb7e6667faf9ed82e31229481552b   Run key: b9bc117ba02c-1795819666
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied — D6 trust boundary: each owner line checks the src shas first, an update line runs validate first, install.bash comes via git archive; the shas are recorded (Correct)
- security-2: applied — D2 pins CWF_SOURCE=file://<abs>/src on every install line and records cwf_source before update (Correct)

Security review: design plan, Task 313 (`c-design-plan.md`)

I read the plan whole, the `.out` changeset (no code is in the window, only the b-/c- phase files), INSTALL.md's "Installing from a local clone" section and its "Upgrading an existing install" steps 1–7, and how `cwf-manage` resolves its source (`.cwf/scripts/cwf-manage:14,171-175`). I did not need the two plan-source histories: the plan adds no code and does not change either test.

The plan is mostly sound. Everything stays inside the task scratch directory and nothing is created in the real repository. Each owner command names the leg's absolute path. The closure reason and `--write` stay with the owner, and no step re-records hashes or widens permissions. FR4(a)–(c) do not apply, since there is no new code and no new prompt surface. The copied v2.0.308 task files are the repository's own history and the migration treats them as data. Two gaps remain, both about where the code the owner runs comes from.

## Findings

1. **The owner runs agent-writable code in their own unsandboxed terminal, with no integrity check first**
   D6/D7 put `src/` and both leg projects under the scratch directory, which the agent's sandbox can write. The agent clones and tags `src/` and seeds and commits each leg. The owner then runs `install.bash` and `cwf-manage update` from that tree in their own terminal, outside the sandbox. INSTALL.md step 2 says the update's sha256 refusal "comes after the release's own scripts have run", so it does not cover this case. Between the owner's install and their `update`, a prompt-injected agent could change `src/`'s tags or the leg's installed `.cwf/scripts/cwf-manage`, and that code would then run unsandboxed. The plan says nothing on this trust boundary.
   Fix: add a decision to D6. Before each owner run, the owner's own line checks that `src/`'s `v2.0.308`, `rehearse-313.3` and `rehearse-tip` resolve to the same shas as in the real repository. Before `update`, it runs the leg's `cwf-manage validate` (owner-run, or as the first part of the owner's line). Take `install.bash` with `git archive --remote=file://<abs>/src <tag> scripts/install.bash`, as INSTALL.md shows, not from a working-tree file in `src/`. Put those shas in the AC2 record.
   Grade: Correct, important

2. **No owner line pins `CWF_SOURCE`, so "the only source" is not enforced**
   D2 says `src/` is the only source. D6 names only `CWF_REF=v2.0.308 / rehearse-313.3` for the starting install, and D2's rationale names `update <tag>` and `CWF_REF=<tag>`. Without `CWF_SOURCE`, the installer's default source is the GitHub URL (INSTALL.md option table). `update` then falls back to the `cwf_source` that install recorded in `.cwf/version` (`cwf-manage:171-175`). So Leg A could install v2.0.308 from the network and send `update rehearse-tip` back there. That is the FR4(d) env-var surface left implicit.
   Fix: D6's install line sets `CWF_SOURCE=file://<abs>/src` explicitly, and AC2 records `cwf_source` from each leg's `.cwf/version` before `update`.
   Grade: Correct, important

```cwf-review
state: findings
findings: 2
security: 1,2
summary: the owner runs installer and updater code from an agent-writable scratch tree in their own terminal with no prior sha or validate check, and no owner command pins the local clone as source, so an install can silently come from the network
```