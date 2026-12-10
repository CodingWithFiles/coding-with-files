<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 322
     Window start: 07e1e98ca90b81a20a798db1007fea4e494e067f   Run key: 07e1e98ca90b-1796832581
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — important; the rest binds each report's body_bound (length, sha12) and is verified with author_response_region, so a later Author Response does not break it (Correct)
- misalignment-2: applied — minor; known_to_git for index and HEAD, confirm_typed for the confirmation, and a plan/apply module the script calls (Simple)
- misalignment-3: applied — minor; the displayed lens set is expected_lenses with the task's vintage (Correct)
- misalignment-4: applied — minor; the environment seam is dropped, as improvements-2 (Simple)
- misalignment-5: applied — minor; the route is documented where discard is: checkpoint-commit.md, the skills that meet the refusal, the glossary and the deny list; COMMANDS.md is dropped (Correct)

## Misalignment review: design, Task 322

**Inputs.** The predecessor marker names the misalignment lens for the requirements phase. Both of its findings were dealt with:
- The old FR11 is now FR12. It cites the anchor ladder, and D5 extends step 0 rather than restating the ladder.
- On the launch ledger, the design checked the code and found that the ledger names no lens (`ledger_entry_text`). It moved the display to a lens set fixed in code and says why.

The alignment set has one defect, a truncated `applies-when` on `central-template-pool`. That entry does not apply, because no template or phase set changes. These entries do apply:
- `hash-updates.md`: Constraints cover it.
- `docs/conventions/perl.md`: core modules, `use utf8;`, I/O through `CWF::IO`.
- `glossary.md`: a `rested round` entry is planned.
- `docs/conventions/design-alignment.md`: a new helper name.
- `git-path-output.md`: the D3 git calls.

D1 (`excluded` grammar plus a framed list after the terminator), the D2 single bound, and the reuse of `phase_round_records` as the one reader all match existing abstractions. I checked the design's claims against `TaskState.pm`, `IO.pm`, `ReportPreserve.pm`, `Privacy.pm`, `cwf-checkpoint-commit` and `cwf-review-round-discard`.

## Findings

1. **The rest binds whole-file SHA-256 instead of the existing report body bound**
   - **What is wrong:** D3 and D4 seal each rested report by its whole-file SHA-256, and D5 makes `privacy_fix` skip rested runs. CwF already has a primitive for this: a kept report's sealed tail, `CWF::ReportPreserve::body_bound` (`[length, sha12]` of the octets after the Author Response stub). It is checked by `author_response_region` and is the bound `privacy_fix`, `fix_region` and `author_response_line` already use. The Author Response block is hand-edited after the round by design (`ReportPreserve.pm` l.1090). Under whole-file binding, an author response written after the rest turns into `rested-reports-changed`, an integrity refusal that no command resolves.
   - **What to do:** record `report <key> <lens> <len> <sha12>` from `body_bound`, and verify it in D4 with `author_response_region`. `privacy_fix` can then treat a rested run like a recorded one, passing the rested bound as its region, and the special skip goes away.

   Grade: Correct, important

2. **D3's absence checks hand-roll a probe that `known_to_git` already performs**
   - **What is wrong:** D3 plans raw `git ls-files` and `git cat-file -e` calls for the index and HEAD checks. `CWF::TaskState::known_to_git` (l.3784) already answers "in the index, or in HEAD" for a task record. It uses `pinned_git` (no replace refs, no grafts), guards against a nested repository, and its comment documents the exact never-committed residual that FR6 accepts.
   - The confirmation is also described through `read_tty_line`, but the discard helper uses `CWF::IO::confirm_typed`.
   - The discard helper keeps its logic in a module (`CWF::Privacy::discard_plan` / `discard_apply`) and its script is 76 lines. D3 says it "mirrors" that helper but does not say where the eligibility logic lives.
   - **What to do:**
     - Use `known_to_git` for the index and HEAD checks. Add only the `<base>..HEAD` history walk, through `pinned_git`.
     - Use `confirm_typed` for `rest <key>`.
     - State the plan/apply split into a module, so tests can reach the eligibility logic without a TTY.

   Grade: Simple, minor

3. **The FR7 lens set re-derives `expected_lenses` and drops the Privacy cutover**
   - **What is wrong:** the requirement corrections and D3 describe the displayed set as "the canonical set for that phase letter, after `%PHASE_LENS_OVERRIDE`". `CWF::TaskState::expected_lenses($letter, $vintage)` (l.908) already returns that set, and its comment calls it the one source `_judge_round` reads. It also removes Privacy for tasks before `PRIVACY_LENS_CUTOVER`. If the display derives the set again without the cutover, a stuck round from an older task shows Privacy as "no report: clean or not launched — unverified" when that lens never existed for the task.
   - **What to do:** have D3 call `expected_lenses` with the task's vintage.

   Grade: Correct, minor

4. **The test-only environment variable has no precedent in production code**
   - **What is wrong:** D2 adds `CWF_TEST_CONTEXT_MAX_LINES`, read by production code in the shared reader and the writer. No CwF code reads a test-only environment variable today. The established seam is an `our` package variable that tests `local` (see the `%PHASE_LENS_OVERRIDE` comment at l.893–895). A reader in any process can also be lowered by the environment, which widens the bound's surface for a test convenience.
   - **What to do:** prefer `our $CONTEXT_MAX_LINES` for in-process reader tests. For the writer, prefer a fixture that really exceeds 256 block lines, for example through declared rules. If the env seam stays, say why it is the first of its kind.

   Grade: Simple, minor

5. **The planned documentation homes do not match the sibling owner route**
   - **What is wrong:** Constraints say the new helper is listed in `COMMANDS.md`. That file is the skill reference and lists no command helpers; `cwf-review-round-discard` is not in it. The discard route is documented where its refusal is met: `.cwf/docs/skills/checkpoint-commit.md` (l.157), the exec SKILLs' refusal handling, the glossary, and the `cwf-claude-settings-merge` deny list. A `record-absent` refusal arises for the plan family as well, so the plan-review docs are also where an author meets it.
   - **What to do:** document the rest route in the same places as discard: `checkpoint-commit.md`, the skills that handle the round-end refusal (plan and exec), the glossary and the deny list. Drop `COMMANDS.md`, or say why this helper is the first one listed there.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 5
summary: rested-report seal uses a whole-file SHA-256 that a later author response breaks, where the existing report body bound would not; the eligibility probe re-implements known_to_git; the lens display bypasses expected_lenses and its Privacy cutover; a test-only env var is a new pattern; docs placed unlike the discard helper's
```