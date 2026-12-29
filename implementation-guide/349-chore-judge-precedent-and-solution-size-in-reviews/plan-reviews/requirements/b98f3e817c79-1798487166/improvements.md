<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: requirements   Task: 349
     Window start: b98f3e817c795bbc7129184aa7921245f0dfdde9   Run key: b98f3e817c79-1798487166
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — important; FR4 and AC5 ask of the current work whether a cause behind the earlier findings is still there, as proposed, so nothing waits for this round's other reviewers (Correct)
- improvements-2: applied — important; FR4 names both misalignment reviewers, so f- is covered: the owner's change is not limited to plans, and narrowing it would leave out the phase where Task 322 failed (Useful)
- improvements-3: applied — minor; FR2 names both reviewers and gives each one question, which keeps both lenses and avoids two reports of one defect (Efficient)
- improvements-4: applied — minor; a constraint says the new text replaces what it overlaps, and names the places (Simple)

# Improvements review: Task 349 b- (requirements), round 1

Prior context:
- `a-task-plan.md`: read in full.
- `prior_lens_review`: absent, no previous reviewed phase.
- `prior_round_lens_review`: none, first round.
- The changeset file: read in full. It covers a- and b-, plus template stubs for d- and e-.
- `plan_source_history` for `phases.md`: not read beyond one filter that matched nothing. The plan cites that file only in its boilerplate status line, and no finding turns on it.

I also read:
- `standing-requirements.md` and the backlog entry
- the misalignment plan reviewer
- `plan-review.md` § "Weighing a finding" and its launch and prior-round parts
- the glossary entries for round limit, agent close, flag and important finding

**Should this be built?** Yes. 45% of later rounds with findings were firm repeats, and seeing the repeat did not cure it (23 of 27). The status quo does not cover FR4's owner route either: at the round limit the agent closes the phase itself unless a flag is `raised`. FR1 is the owner's named wording, and a pointer in its place was already rejected in `standing-requirements.md` § "Why". FR3 is a sentence or two in one file.

## Findings

1. **FR4 needs this round's findings from every lens, which its reviewer cannot have**

   FR4 and AC5 ask the misalignment reviewer whether "the round before it and this one share a cause, judged across every reviewer's findings". `plan-review.md` launches all reviewers in a single parallel message. While misalignment runs, the other lenses' findings for this round do not exist.

   Met literally, FR4 needs a second, serial review pass, or a further reviewer after the round. That is a new part, and more wall time in every later round. The Constraints section notes only the independence exception, not this.

   Simpler alternative (mine, not in the plan): from round 2, the reviewer reads every lens's reports from the *previous* round, with their Author Responses. It then asks of the *current plan*: "is the cause behind those findings gone, or was only the symptom fixed? If it is still there, what design makes it impossible?"
   - It stays parallel and needs only the one input exception already accepted.
   - It targets what the Evidence section says is still wrong: "seeing it does not remove the cause".
   - It can act before the next symptom is reported, rather than after.
   - What it loses: a cause that first shows as shared through another lens's new finding this round is caught one round later. The author's own step-back, which stays, covers that gap.

   Reword FR4 and AC5 to this. The owner chose the form "finding first", and this keeps it. If the author thinks it changes what the owner agreed, put it to them.

   Grade: Correct, important

2. **FR4 does not say which phases it covers, and a-'s open question on this is unanswered**

   FR4 says "a phase's second round" and "the misalignment reviewer". There are two such reviewers: `cwf-plan-reviewer-misalignment` and `cwf-misalignment-reviewer-changeset`. They have separate definitions and separate input plumbing (`plan-round-resolve` and `security-review-changeset`).

   a- asked whether the exec-phase reviewers need the questions, since Task 322's repeats were in f-. The Evidence table counts 12 of 62 firm repeats in implementation, and b- never settles it. The answer roughly doubles FR4's file changes, so d- would be guessing.

   State the scope in FR4. The options:
   - **Plan phases only.** This covers 50 of 62 repeats for about half the plumbing. The author's step-back carries f- and g-.
   - **Exec phases too.** This also covers the case that prompted the task.

   Plan-only is the cheaper trade on the counts. It leaves out the phase where Task 322 failed, so it should be the owner's decision, not a silent narrowing.

   Grade: Useful, important

3. **FR2 does not name its reviewers, and the promised one-lens-or-two weighing is missing**

   FR2 says only "a … plan review". The Trade-offs section implies two reviewers. a- said that asking one lens "would halve the cost, and is weighed in requirements", but b- does not weigh it.

   The owner named both lenses, so do not drop one silently. State "improvements and misalignment" in FR2, with one line on why two are worth it. If one is judged enough, put that to the owner. A split that keeps both lenses is one question each:
   - improvements asks whether the solution is more complex than the problem, which is its existing focus;
   - misalignment asks where else the fact is stored, which is its overlap focus.

   This halves the text and avoids two reports of one defect. The cost is losing the second opinion on each question.

   Grade: Efficient, minor

4. **Nothing requires the new text to replace the text it overlaps**

   a-'s top risk is that the fix outgrows its problem, and its mitigation is "prefer replacing text to adding it". b- carries that over only for the "Applying the model" sentence. Two overlaps already exist:
   - The improvements plan reviewer's design bullet asks "Is the architecture as simple as possible? … fewer moving parts?", which is close to FR2's first question.
   - `plan-review.md` § "Weighing a finding" twice states that a fix more complex than its problem is probably wrong. That is FR1's rule in a second wording.

   Add one clause to FR2 or the Constraints: the new questions replace the overlapping prompts in the reviewers' bullets, and "Weighing a finding" cites the rule rather than restating it. No new requirement is needed.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: the repeat-cause check needs other reviewers' same-round findings, which parallel launch makes unavailable; asking whether last round's causes are gone from the current plan is simpler; whether exec reviews are covered is also undecided
```