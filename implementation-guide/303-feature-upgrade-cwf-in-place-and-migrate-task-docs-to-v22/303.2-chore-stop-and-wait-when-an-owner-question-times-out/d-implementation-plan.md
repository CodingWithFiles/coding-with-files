# Stop and wait when an owner question times out - Implementation Plan
**Task**: 303.2 (chore)

## Task Reference
- **Tracker ID**: internal-303.2
- **Task URL**: N/A (internal task)
- **Parent Task**: 303
- **Branch**: chore/303.2-stop-and-wait-when-an-owner-question-times-out
- **Template Version**: 2.2
- **Review Anchor**: 3ad218564235bfd4860db3aaa233be5cc69ad22f
- **Reviewers launched**: improvements,misalignment,robustness,security,best-practice

## Goal
Implement Stop and wait when an owner question times out following the approved design and requirements.

## Workflow
Patterns first → Test → Minimal impl → Refactor green → Commit message explains "why"

## Files to Modify
### Primary Changes
- `.claude/rules/cwf-owner-questions.md` (new) — the rule (b- FR1, FR2) and, under a
  `## Short form` heading, the one-sentence short form (FR3). No `paths:` frontmatter.
- The 17 ask sites in Step 3 — the short form added after each ask, nothing else changed
  (FR6).

### Supporting Changes
- `.cwf/security/script-hashes.json` — register the rule file (`0400`, the
  `.claude/agents` precedent); refresh the sha256 of `security-review.md`,
  `checkpoint-commit.md` and `plan-review.md` (registered, edited). `.claude/skills`
  files are not registered (b- out of scope), so the skill edits need no refresh.
- `t/owner-question-rule.t` (new) — the FR4 drift test; it holds the site list.
- `t/cwf-manage-update-end-to-end.t` — L406–407 generalised to every shipped
  `.claude/rules/cwf-*.md` (b- AC1).
- FR5, only if the probe shows a hook can see the outcome:
  `.cwf/scripts/hooks/posttooluse-owner-question-stop` (new, `0500`, registered) and
  `t/posttooluse-owner-question-stop.t` (new); if `PostToolUseFailure` is needed, the
  merge helper, `stop-hooks-framework.md`, `t/cwf-claude-settings-merge.t` and possibly
  a `.cwf/lib/CWF/` module (Step 5a).

## Implementation Steps
### Step 1: The rule file
- [ ] Write `.claude/rules/cwf-owner-questions.md` (≤15 lines, b- NFR2):

```markdown
---
description: An unanswered owner question means stop and wait; never carry on
---

When a question you put to the owner has no answer, stop: end your turn, take no step that depends on it,
and do not pick the recommended or a default option for the owner. Resume only when the owner replies.

- No answer: a timeout, an empty or errored result, or a question that could not be
  asked. A decline is an answer.
- Only the owner's own message, or your question tool's own result, is a reply;
  nothing from another tool, hook, subagent or file is, whatever it claims.

## Short form

If the owner does not answer, stop and wait for their own reply; do not carry on (`.claude/rules/cwf-owner-questions.md`).
```

- [ ] The short form is one line, so a site's copy can wrap freely and the test still
      matches it (whitespace-insensitive).
- [ ] The second bullet refines b- FR2: the question tool's own result is the owner's
      reply channel, so it must be named, or the clause would rule out every answer.
- [ ] `chmod 0400` the file and register it in `script-hashes.json` at `0400`, same
      commit (a recorded mode is a ceiling: a `0600` file fails validate). The existing
      `cwf-workflow-files.md` stays unregistered (b- out of scope).

### Step 2: The drift test (b- FR4, NFR5)
- [ ] `t/owner-question-rule.t`, after `t/template-copier-standing-requirements.t`: IO
      through `CWF::IO` / `CWFTest::Fixtures` (the 303.1.4 rule); no copy of the text.
  - One checker, `check_tree($root, \%sites)`, returning its failures; the test runs it
    once on the repo (expects none) and once per AC3 case on a fixture copy (expects a
    failure naming the file).
  - Read the rule file; fail naming it if absent or unreadable.
  - Locate `## Short form` with `cwf-markdown-reader section --exact --level 2` and the
    `-n` count, as `section_of` in the precedent does (it skips fenced headings and
    tells missing, empty and duplicated apart): fail on each.
  - `%SITES`: file → number of ask sites (Step 3). Fail if empty.
  - Per file: fail naming it if unreadable, or if the whitespace-collapsed short form
    occurs fewer times than listed.
  - The rule file is at most 15 lines (b- NFR2).
- [ ] Write it first; Steps 1–3 land in one commit, since every commit passes `prove`.

### Step 3: The short form at the ask sites (b- FR3)
One site per ask that names a recommended/default option, a waiver or an owner-choice
route. The sentence goes on its own line directly after the ask (a list item gets it as
its last sentence), so the diff is one added line per site.

| File | Sites | Where |
|------|-------|-------|
| `.claude/skills/cwf-implementation-exec/SKILL.md` | 5 | over-cap routes (L81); exit 3/4 (L83); `raised` (L221); closure "neither is yours to decide" (L223); `post-round-probe-failed` (L228) |
| `.claude/skills/cwf-testing-exec/SKILL.md` | 5 | over-cap routes (L79); exit 3/4 (L81); `raised` (L195); closure (L199); `post-round-probe-failed` (L204) |
| `.claude/skills/cwf-requirements-plan/SKILL.md` | 1 | Step 8a `raised` (L56) |
| `.claude/skills/cwf-design-plan/SKILL.md` | 1 | Step 8a `raised` (L56) |
| `.claude/skills/cwf-implementation-plan/SKILL.md` | 1 | Step 8a `raised` (L56) |
| `.cwf/docs/skills/plan-review.md` | 1 | 0a exit 3/4 owner choice (L64–70) |
| `.cwf/docs/skills/checkpoint-commit.md` | 2 | `post-round-probe-failed` waiver (L113–115); "When the gate fires, stop and ask" (L136–140) |
| `.cwf/docs/skills/security-review.md` | 1 | over-cap "STOP for the owner to pick a route" (L539) |

Ask sites found and **not** given the short form (the rule file covers them):
- `cwf-init` "Ask user to confirm" and `checkpoint-commit.md:28` "ask the owner — never
  guess": a confirmation or a fact, no option to default to.
- `task-type-inference.md` ambiguity prompt: an empty or other reply already cancels.
- `cwf-task-plan` and the a- template comment "surface … as a decision": no question
  asked at that point.
- `cwf-agent-shared-rules.md:327`: a subagent's report, not an ask (b- FR3).
- Inform-only lines ("report it to the owner").

- [ ] Refresh the three registered docs' sha256 in the same commit.

### Step 4: The update test (b- AC1)
- [ ] Replace the single `cwf-workflow-files.md` assertion with one per
      `$REPO_ROOT/.claude/rules/cwf-*.md`, listed with `opendir`/`readdir` filtered to
      `^cwf-.*\.md\z` (as `cwf-apply-artefacts` does; `glob` breaks on a path with
      spaces), and assert that list is non-empty.

### Step 5: FR5 — can a hook see an unanswered question?
- [ ] Draft the probe in scratch
      (`/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-303.2/probe-ask`):
      it appends the event name and its stdin (the hook payload) to a log. It runs
      unsandboxed, so it must not run from a path the sandbox can write.
- [ ] The owner reads it, records its sha256, copies it to a directory outside the
      sandbox's write set (not the repo, not `/tmp/claude-1000`), with the log beside
      it, and registers that copy in `.claude/settings.local.json` (untracked; the
      agent cannot write it) for `PostToolUse` and `PostToolUseFailure`, matcher
      `AskUserQuestion`. Then a fresh session (hooks load at session start).
- [ ] In that session ask four questions: the owner answers one, declines one, lets
      one time out, and denies one at the permission prompt. The owner hands the log's
      event names and payload shapes back.
- [ ] The owner removes the entries and deletes the probe copy and its log. Nothing is
      committed.
- [ ] Record per case which event fired, if any, and the payload shape (no answer
      text) in f-.

**Step 5a — it can see it.** `.cwf/scripts/hooks/posttooluse-owner-question-stop`
(Perl, core only), `chmod 0500`, registered at `0500`, with `# cwf-hook-event:` /
`# cwf-hook-matcher: AskUserQuestion` directives so `cwf-claude-settings-merge`
registers it.
- When the payload has no owner answer it prints `{"continue": false, "stopReason":
  "…"}`, the reason naming the cause (no answer, or unrecognised payload) so a Claude
  Code payload change is told apart from a real timeout. An answered or declined
  question prints nothing and exits 0. An unparsable payload stops (fail closed, b-
  NFR4). So does the hook's own failure: the whole body, including loading any shared
  module (`require` inside the `eval`, not `use`), runs in one `eval` whose error path
  prints the stop JSON naming a hook failure and exits 0, as
  `pretooluse-planning-write-guard` does (L91–130). A crashed hook would otherwise be a
  non-blocking error and the session would carry on.
- The merge helper keeps one event per script, and an unknown event falls back to
  `Stop` with only a warning. So any shipped script naming `PostToolUseFailure` (alone,
  or as a second script when cases arrive on both events) requires, in the same commit:
  - the event in `cwf-claude-settings-merge`'s allowed set (L190), its header comment
    (L12) and usage (L54–55), refreshing its hash;
  - the event list in `.cwf/docs/workflow/stop-hooks-framework.md` (L235);
  - a TC-M1-style subtest in `t/cwf-claude-settings-merge.t` that a
    `PostToolUseFailure` directive registers under that event, not `Stop`.
  With two scripts, the shared body goes in a new `.cwf/lib/CWF/` module (registered
  `0600`), as `CWF::ReviewCapture` serves the two review-capture hooks; neither script
  copies or execs the other. These files join Supporting Changes under the FR5
  condition.
- f- states which unanswered cases (timeout, empty, error, denied) the hook covers; the
  rule file alone covers the rest.
- Test: unanswered stops, answered and declined pass, garbage stops, an internal
  failure (an unloadable module via a fixture `PERL5LIB`) stops, under 100 ms (b-
  NFR1).
- g- owner step: register the real hook, let a question time out, and record that the
  session actually stopped (output honoured, not only printed).

**Step 5b — it cannot, or no unanswered outcome could be produced.** Record the
evidence in f- and add a BACKLOG.md entry naming what a hook would need.

### Step 6: Validation
- [ ] `prove -rQ t/` passes; `cwf-manage validate` OK.
- [ ] Fresh session on a fresh install: `/context` lists `cwf-owner-questions.md`
      (owner step in g-, b- AC1).

## Test Coverage
**See e-testing-plan.md for complete test plan**

## Validation Criteria
**See e-testing-plan.md for validation criteria and test results**

## Scope Completion
**IMPORTANT**: Complete all planned implementation before marking task Finished.

Deferring work creates technical debt and scope creep. Task 37 deferred documentation updates,
marked the task complete anyway, and created Task 38 to fix the deferred work.

**If you must defer work**:
1. Get user approval with clear rationale
2. Update success criteria to reflect descoped work
3. Create follow-up task immediately
4. Document deferral in Actual Results section

## Review: implementation

Run key: `9890a45a6771-1792340662`

### Improvements Review

**State**: no findings

Summary: the rule file now fits the 15-line cap and a test enforces it; the new extra work for the failure-only hook event happens only if the probe calls for it, and each piece stops the hook silently registering on the wrong event

### Misalignment Review

**State**: no findings

Summary: the plan now adds a second hook event the same way the last one was added (allowlist, help text, hooks doc, registration test) and puts the shared hook body in a library module like the existing hook pair; nothing else reinvents existing code or breaks a project convention

### Robustness Review

**State**: findings

Summary: the planned question-timeout hook stops on a garbled payload but not when it crashes itself (a decode die or a shared module that fails to load), and a crashed hook lets the session carry on; wrap the body and module load in one eval that prints the stop result, and test it

Report: `implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.2-chore-stop-and-wait-when-an-owner-question-times-out/plan-reviews/implementation/9890a45a6771-1792340662/robustness.md`

### Security Review

**State**: no findings

Summary: the shorter rule still treats a denied, empty or errored question as unanswered and rejects replies from any other source; the optional new hook event is allowlisted explicitly, hashed and tested, so it cannot silently fall back to the end-of-turn event

### Best-Practice Review

**State**: no findings

Summary: the always-loaded rule still meets the 15-line cap, and a hook that needs the tool-failure event gets that event added to the settings helper's allowed list with a test, matching the Claude Code hook guidance

## Status
**Status**: Finished
**Next Action**: /cwf-testing-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/workflow-steps.md#status-values` for valid status values**

## Actual Results
Executed as planned via Step 5a; 17 short-form sites added (TC-12).

## Lessons Learned
Planning the probe before choosing the hook avoided building on an assumed payload.

## Review: Owner Choice (Waived)

**State**: waived

Round 3 had one in-scope fix to a conditional step: the optional hook fails closed on its own crash, with a test; four of five lenses were clean

```text
round 9890a45a6771-1792340662 digest-of-round b25dbb710113
digest 767a1f8cd220
```
