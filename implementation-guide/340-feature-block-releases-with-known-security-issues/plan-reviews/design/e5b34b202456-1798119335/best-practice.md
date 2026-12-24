<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: design   Task: 340
     Window start: e5b34b2024568290dbeaf57517215e39c89106b0   Run key: e5b34b202456-1798119335
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- best-practice-1: applied — minor; matching by title goes instead. An impact needs a UID on its entry, so the case cannot arise (Simple)

I assessed the current design plan, and the edits to `b-requirements-plan.md`, against the best-practice sources that bear on a design.

**What I read**
- **Read in full, `software-design`:** `data.md`, `simplicity.md`, `interfaces.md`, `decisions.md`, `existing-systems.md`.
- **Read in full, `perl`:** `command-line.md`, `regular-expressions.md`, `error-handling.md`.
- **Read in full, `claude-code`:** `security-design.md`.
- **Not opened this round:** the other `software-design`, `perl` and `claude-code` files, and all of `requirements`, `golang`, `postgres`, `agentic-saas` and `product-development`. I set the last four aside by subject.
- **Code checked, in part:** `CWF::Backlog` (retired blocks), `backlog-manager retire`, `CWF::Seal::_closure`, `finding_resolution_refusal` and `owner_question` in `CWF::TaskState`, and `CWF::Common::parse_semver`.
- **Code not opened:** `TrustFiles`, the hook installer and the dispatcher. I have not checked what the plan says about those.
- **Not opened:** the supplied history of `.cwf/docs/workflow/phases.md`. No finding turns on it.

**Earlier reports:** both markers name my lens.
- **Previous phase:** both findings are applied, in AC5 and AC6.
- **Previous round:** both findings are applied. The option is now `--release`, and D6 step 5 merges an issue found by both steps into one line.

**Edits to `b-requirements-plan.md`:** no finding. FR7 and AC4 agree with D6 on a lowered impact, a first release, and a release that descends from none of the remote's.

**Where the changed parts follow the sources**
- `parse_semver` is made strict in the one shared place, not worked around in the check (`regular-expressions.md` 150 and the `/a` note; `data.md`, one owner per representation). The current pattern does have both faults the plan names.
- The reason for "not fixed" reuses the existing note, so it is stored once (`data.md`, "Keep One Source of Truth").
- D3's account of the two places that turn a route into text matches the code. `owner_question` falls through to the owner, and `_closure` to flagging.
- D6 states what the simpler comparison gives up (`decisions.md`, trade-offs and consequences).

One small point remains.

## Findings

1. **The matching rule does not cover an issue that has a UID on one side only**

   D6 step 4 matches issues "by UID, or by title when they have none". It does not say what happens when an older backlog version has no UID for an issue and the other side has one. Retiring causes exactly this: `cmd_retire` in `backlog-manager` mints a UID for an entry without one and writes it only to the changelog block. Read literally, the old version is keyed by title and the retired block by UID, so they do not match. An issue that was fixed would then be listed as gone, and the owner asked about it. FR7 says a fixed issue asks nothing. An issue retired as not fixed would show twice, once without its reason. The error is on the safe side, and applies only to entries that had no UID.

   Source: `~/analysis/software-design-best-practice/best-practice-analysis/decisions.md`, "Settle Open Design Issues Before Coding Them": an issue left open is decided by whoever writes the code.

   Fix: say "by UID when both sides have one, otherwise by title", and that this holds for the changelog's retired blocks too.

   Grade: Correct, minor

```cwf-review
state: findings
findings: 1
summary: release check matches issues by UID or else title, but retiring an entry with no UID mints one only in the changelog, so a fixed issue could be listed as gone and the owner asked about it
```