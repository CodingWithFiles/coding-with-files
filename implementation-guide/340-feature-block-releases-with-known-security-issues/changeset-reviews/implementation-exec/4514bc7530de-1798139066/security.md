<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: security   Phase: implementation-exec   Task: 340
     Window start: 4514bc7530decbd76be7b440db88b12f1104a38e   Run key: 4514bc7530de-1798139066
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- security-1: applied — important; the glossary, INSTALL.md and the script's LIMITS comment will say that a session can make a terminal of its own, so the typed answer does not prove that a person gave it (Correct)

# Security review: implementation-exec changeset, Task 340

Subject: the diff `4514bc7530de..5ceabde9`. I read the code hunks and tests in full, and the unchanged routines the new code relies on: `pinned_git`, `capture_cmd`, `confirm_typed`, `display`, `verify_running`, the hook dispatcher, the `CWF::Backlog` parser and the resolutions parser. This was a review by reading. I ran no tests and did not run the check.

`BACKLOG.md` is outside this window, so I counted its field lines separately. It holds 38 Low and 3 Medium. That matches `security-ratings.md` less the two entries retired in `CHANGELOG.md`.

## What I checked

**(a) Command construction.**
- `cwf-release-check` runs git only through `pinned_git`, in list form with no shell.
- Values that could be read as options are guarded. By-hand values starting with `-` are refused, the URL and remote name come after `--`, and the hook's object id must be hex.
- The hook part passes `"$@"` quoted.
- `rate_text` puts a UID into a command the agent will run. That UID has already passed the resolutions grammar (`[A-Za-z0-9_-]{22}` plus a numeric suffix), so it cannot carry shell characters.

**(b) Git output.**
- Path output is read with `-z`. The pre-push line is read from its end, so an odd local ref name cannot shift the fields. An unreadable line refuses.
- Replace refs, grafts, `log.follow`, `log.showRoot` and signature display are pinned.
- A shallow clone, a failed `ls-remote`, a missing blob, a symlinked backlog and any `die` all end in exit 1.
- Git's own error text and the remote URL are never printed.

**The impact reader.**
- The raw-byte pre-test accepts every heading form the parser can read as the field (`HEADING_RE` against `$IMPACT_LINE`).
- Misplaced, duplicated, misspelt or UID-less fields make the backlog unreadable, and that refuses the release.
- An unknown value reads as High.

**The closing gates.**
- The per-finding route closes both holes: one deferral settling a whole report, and a deferral on a report that cannot be counted.
- `deferred_refusal` takes the flag records from history. It refuses when one is missing or does not verify, and it runs before the waiver logic.
- `past` is passed only by readings of closures already made. The commit hook's calls and the current task's own `verify` stay strict.
- `deferred_refusal` puts the task's path into a glob pathspec. That is safe here because CwF's slug generator emits only `[a-z0-9-]`, and `chain_specs` already relies on the same thing. Any reuse with a path not made that way should use a literal pathspec.

**(c) Untrusted text.**
- Titles, notes, tag names and causes go through the widened `display` or `printable` before they are shown.
- `_announce_warning` now lets readable non-ASCII through. Control, invisible and reordering characters are still escaped, and the log writer encodes its text.

**(d) Environment.** Git's location variables are dropped, and the check works on its own install's clone.

**The deny rule.** It covers the plain form, including shortened, quoted and continued-line spellings. Other forms pass it, such as a different hooks path or a quoted option value containing a space. The documentation already says it stops only the plain form, so I do not count those as findings.

**Owner-accepted limits.** I did not re-raise the gaps recorded as accepted: a rating lowered within one task, and an entry wrongly retired as fixed.

## Findings

1. **The glossary says an agent cannot answer the release confirmation, but it can**

   Where: `.cwf/docs/glossary.md`, new entry "release check": "The owner answers in the terminal, so an agent cannot."

   What is wrong: the confirmation is `CWF::IO::confirm_typed`, whose own comment says it is friction and not a control, because a session can make a terminal of its own. The changeset's own test (TC-16 in `t/cwf-release-check.t`) answers the question from a program through `script(1)`. An agent could wrap the push or the check in the same way and type `yes`. `TrustFiles` does not stop that, because the command has no `--no-verify`.

   Why it matters: this confirmation is the stated safeguard for the riskiest case, an agent that rated its own finding low, or dropped it. An owner who trusts the sentence would take a completed confirmation as proof that a person saw the list. The places that list the ways past the check leave this one out too: `INSTALL.md` ("What the release check does not do") and the `LIMITS` comment in `cwf-release-check`. The glossary's migration-waiver entry already states this same limit honestly, so the new entry is also inconsistent with its neighbours.

   What to do: correct the sentence. For example, say that the question goes to the terminal and is refused where there is none, as in an agent's shell, and that this does not stop an agent that makes a terminal of its own. Add the same limit to the `INSTALL.md` list and the script's `LIMITS` comment. No code change is needed. Refresh the recorded hashes of the glossary and the script.

   Grade: Correct, important

```cwf-review
state: findings
findings: 1
security: 1
summary: the glossary says an agent cannot answer the release check's typed confirmation, but a session can make its own terminal and type yes; the listed ways past the check omit this
```
