<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 335
     Window start: 37968f0f0813df7c014c9e1126829ee24dc383cc   Run key: 37968f0f0813-1798012964
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; same fix as robustness-3 (Correct)
- best-practice-2: applied — minor; git's other options with a separate value are stepped over in the same pattern (Correct)

**What I checked.** I reviewed the design plan as it stands now against the listed best-practice sources.

- **Sources read in full:**
  - Software-design set: `interfaces.md`, `simplicity.md`, `abstraction.md`, `decisions.md`, `validation.md`
  - Perl set: `subroutines.md`, `error-handling.md`, `builtin-functions.md`
  - Requirements set: `domain-properties.md`
- **Sources not opened, chosen by title:** the golang, postgres, product-development, agentic-saas and claude-code sets, and the other files of the three sets above. I judged them not relevant to a Perl/git design.
- **Code read:** `Common.pm` and `cwf-seal` whole; the wrapper, `changed_since` and closure parts of `Seal.pm`; lines 490-859 of `security-review-changeset`. I also searched `.cwf` for git calls and wrapper definitions.
- **Not opened:** the three supplied source histories (`Seal.pm`, `Common.pm`, `phases.md`). My points rest on the current code.
- **Not run:** I have no Bash, so I take the plan's git probes and its reading of git's source as stated.

**Where the plan fits the sources.**
- **One rule in one place:** D1 is justified by many real callers, and D3 keeps `git status` out because no single value fits it. Both match `abstraction.md`.
- **Every wrapper ends in `capture_git`:** I confirmed this for `Seal::_git`, `Upstream::_git`, `pinned_git`, both changeset adapters, `cwf-privgrep` and `cwf-manage`.
- **Decisions are recorded well:** each has its rejected alternatives and trade-offs, as `decisions.md` asks.
- **D2 fixes a real fault:** `cwf-seal:67` tests `!= 0` today, so a git failure goes on to the commit. Separating 0, 1 and anything else matches the `system` guidance in `error-handling.md`.

**For the implementation plan, not a finding.** D4 says both callers "stop with that message" when `unstaged_submodules` dies. In `security-review-changeset` that call needs an `eval` and an explicit exit 1. The comment at line 518 says why: a bare die exits with `$!`, which can read as exit 2 (over the cap).

Two minor points remain. Each is a stated fact that does not hold in general.

## Findings

1. **"A directory on disk means a submodule" is false for a tracked symlink to a directory**
   - **Plan:** D5 has `submodule_advice` treat any listed path that is a directory on disk as a submodule, "which for a tracked path means a submodule".
   - **Why it matters:** Perl's `-d` follows symlinks. A changed tracked symlink that points at a directory passes the test, so its refusal would carry submodule advice that does not apply. The same happens for a tracked file replaced by a directory. The harm is limited to confusing text, because the refusal itself is still right.
   - **Conflicts with:** `~/analysis/requirements-best-practice/best-practice-analysis/domain-properties.md`, "Check Each Domain Property Against the World Before Relying on It".
   - **Do:** state the test as a directory that is not a symlink (`-d` and not `-l`). The code base already uses that form widely, for example `ArtefactHelpers.pm:279` and `plan-round-resolve:776`. The replaced-file case can be accepted in a few words, since the advice text is conditional. No git call is needed.

   Grade: Correct, minor

2. **The step-over of git's own options can miss the command name, and the rule is then dropped silently**
   - **Plan:** D1 finds the command by stepping over git's options, where "`-c` and `-C` take a value". Git also accepts a separate value for others, such as `--git-dir <path>`, `--work-tree <path>` and `--namespace <name>`.
   - **Why it matters:** with one of those, the value would be read as the command name, nothing would match, and the call would run without the rule or any error. No caller does this today: `task-workflow.d/delete:233` uses the `=` form. But D1's stated reason is that "a later call gets the rule without its author knowing about it", and this is the case where it would not.
   - **Conflicts with:** `~/analysis/software-design-best-practice/best-practice-analysis/interfaces.md`, "Be Strict at an Interface From the First Release", and `abstraction.md` in the same directory, "Keep Internals Out of the Common Case, and Document Where the Layer Leaks".
   - **Do:** include those options in the same value-taking pattern as `-c` and `-C`, which adds no branch. Otherwise, say in `capture_git`'s comment that only the `=` form is supported.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 2
summary: the submodule advice test treats any directory on disk as a submodule, which is wrong for a tracked symlink to a directory; and the shared git wrapper would silently skip the ignore rule for a later call that passes a git option such as --git-dir with a separate value
```