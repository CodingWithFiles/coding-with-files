<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: robustness   Plan type: requirements   Task: 256
     Plan revision: 70d9ccea06b2f90a78038c39972efe6f21c0a2a6   Run key: 70d9ccea06b2
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

# Author Response

- Already-armed host exits 1 and aborts an upgrade: applied — FR5 rewritten around it, AC6 requires exit zero.
- Arming can succeed while leaving the host inert: applied — FR1 acceptance (b), AC2.
- Disarm path never exercised: applied — FR8 acceptance (e), AC9.
- Instructed-but-unobserved tie-break: applied — FR3 third bullet.
- AC1 unverifiable as written: applied — HOME-redirected temp dir named in AC1 and Constraints.
- NFR3 bullet needs an AC: applied, but in regression form per the improvements lens — the test already exists.
- Arming under sudo / foreign HOME: applied — NFR4 clause, AC11.

Read the plan, `a-task-plan.md`, and the shipped surfaces it constrains (`/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/tool-check-seed`, `/home/matt/repo/coding-with-files/.cwf/lib/CWF/ToolCheck/Plugin/AgentScope.pm`). No prior-lens review existed for this task, so nothing was carried in.

The plan is unusually strong on failure-mode framing for a requirements doc — FR5/FR6/NFR5 name the create-once, staleness and lockout hazards explicitly, and FR8 refuses argument-in-place-of-transcript. Findings are about edge cases that fall between the stated requirements, and about criteria that are stated but unverifiable as written.

**1. The already-armed host is a non-zero exit today, and no requirement says it must stop being one.** FR5 requires the skip to be reported as a deliberate outcome (NFR2 restates this), and NFR5 requires re-running to be convergent. But `cmd_seed_agent_scope` currently prints `[CWF] ERROR: … already exists; refusing to modify it` and `return 1` (tool-check-seed:261-269). Any arming surface that shells out to the seeder — the obvious implementation of NFR3's "one writer" — gets exit 1 plus an ERROR line on *every* upgrade of an already-armed host, which under `set -e` in `scripts/install.bash` aborts the install. Add a requirement that the already-exists outcome is distinguishable from a genuine write failure **by exit status**, not only by message text, and that the arming caller treats it as success. Without that, FR5 and NFR5 are satisfiable by prose while the shipped behaviour fails both.

**2. Arming can succeed and leave the host inert, with no requirement to detect it.** `load()` marks the plugin `inert => 1` when the lint keeps no rules (AgentScope.pm:617-622), and an inert plugin abstains — a silently unbound host that reports success. NFR3's "examples asserted in `t/`" catches a bad pattern at CI, not on a host whose Perl behaves differently. FR1's acceptance asserts `inert: no` but assigns the check to a separate `--check` run a human must remember. Require the arming path to verify what it just wrote — load the layer back, assert a non-empty kept set — and report loudly if the host would be inert. This is the difference between fail-closed and fail-silent for the whole task.

**3. The disarm path is required to exist but never required to work.** AC7 requires the disarm path be documented and reachable from `--check`; AC9 requires `h-` state it. Nothing requires it to be *exercised*. For a machine-wide bound armed on upgrade (Risk 1), the degradation path is the only thing standing between a bad permit and every reviewer on the host refusing checks, and it is the one thing verified by assertion only. Extend FR8/AC8 with a fifth observation: in the fresh session, disarm and show the previously denied call proceeding. That costs one more capture in a session already being run.

**4. FR3's evidence standard has no rule for the instructed-but-unobserved capability.** FR3 requires every permit name observed invocations, and `a-task-plan.md` flags observed traffic as "the one input not already in the repository". A capability that the shared rules *instruct* (e.g. `cwf-markdown-reader section "…"`) but that no captured session happens to exercise falls under FR3's bar and gets excluded — producing exactly Risk 2, a denial that reads as reviewer laziness. Requirements should state the tie-break rather than leaving it to `c-`: an instructed-but-unobserved capability is permitted with "instructed, unobserved" recorded as its reason, or it is excluded and the instruction is removed in the same change. Silence here lets the evidence reform under-permit.

**5. AC1 is not verifiable by any means the plan names.** "On a host prepared only by the ordinary setup path" describes a clean machine; nothing in the plan says how that is observed. The seeder keys off `$ENV{HOME}` (tool-check-seed:251), so a `HOME`-redirected temp dir gives an automatable form of AC1, leaving only FR8 needing a genuine fresh session. State the verification method in AC1, otherwise it degrades into the argument FR8 explicitly forbids elsewhere.

**6. NFR1, NFR2 and NFR3 carry no acceptance criteria.** AC1–AC11 map FR1–FR9, NFR4 and NFR5. NFR3's third bullet — every rule's `examples` asserted against the shipped pattern *and against that example concatenated with each composition suffix* — is the direct, testable fix for the unquoted-title failure FR3 cites as its motivating incident, and it is the one item most likely to be quietly dropped in `d-`. Give it an AC.

**7. Unaddressed edge case: arming under `sudo`, or with `HOME` pointing elsewhere.** If the ordinary setup path can run elevated, `ensure_parent`/`atomic_write` create `~/.cwf/tool-check/agent-scope/settings.json` mode 0600 owned by root under root's `HOME`, or under the invoking user's `HOME` but root-owned. The user's session then sees an unreadable trusted layer, which `load()` handles by dropping it (AgentScope.pm:532-538) — correctly, but the result is a host that reports armed and is not. Add a requirement that arming refuses, rather than proceeds, when it would write a layer the invoking user cannot subsequently read, and that `--check` distinguishes "absent" from "present but unreadable".

FR2, FR4, FR6, FR7, FR9 and the Constraints section I have no robustness findings on; FR6 in particular is right to permit "stated as a limitation" as an outcome, since silence is the failure it is guarding against.

```cwf-review
state: findings
summary: arming can succeed while leaving the host unbound, the already-seeded path exits non-zero and would abort an upgrade, and the only degradation route is documented but never exercised
```