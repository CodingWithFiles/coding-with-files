# Block releases with known security issues - Design
**Task**: 340 (feature)

## Task Reference
- **Tracker ID**: internal-340
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/340-block-releases-with-known-security-issues
- **Template Version**: 2.2

## Goal
Say where a security impact is recorded, which program reads it before a release, and what changes in the closing gates.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `BACKLOG.md`'s format, `CWF::Backlog` and `backlog-manager`: changes. One optional field, one validator rule for each
  file, two options (D1, D2). Files without the field read as before.
- `cwf-record-finding-resolution`: changes. It refuses two flags it takes today (D3).
- The closing gate (`CWF::TaskState::finding_resolution_refusal`, `CWF::Seal`): changes, and gets stricter only (D3, D4).
- The installed git hooks: change by one new part. The code that lays them down stays: it installs any part the hash
  manifest records, and `pre-push` is already a hook the dispatcher knows.
- `BACKLOG.md`'s entries: change by the rating pass (D9).
- Not named in a-: `CWF::ToolCheck::Plugin::TrustFiles` changes by one rule (D8). `CWF::Common::parse_semver` changes: it
  accepts a trailing newline and non-ASCII digits, and the check needs it strict. The `versioning.last_released` test in
  `CWF::Validate::Config` has the same fault and is fixed with it, which retires the backlog entry for both.
  `CWF::IO::display` changes: it also marks characters that cannot be seen (D7).

### D1: The impact is a field of the backlog entry
`### Security-Impact: Low | Medium | High`, beside `Priority` and spelt the same way. An entry without it is not a security
issue.
- `CWF::Backlog` gets the one reader of the field. It accepts one form, and a backlog that holds anything else *records an
  impact and cannot be read*. The parser reads a field only among an entry's leading ones and skips a misplaced one without a
  word, so the reader first looks for *impact lines*: any line that starts, after any blanks, with a heading mark or bold and then
  `security impact`, in any case and with `-`, `_` or a space. This test must accept every line the parser reads as the field.
  - None anywhere, fenced lines included: the backlog records no impact, and is not parsed.
  - Otherwise it must parse; the unfenced impact lines must be as many as the fields read; and an entry with the field must
    have it once, and have one valid UID. If not, it cannot be read.
  - Fenced lines count for the first test because an unclosed fence hides everything below it, and only parsing finds that.
    A fenced example in a valid file is still no impact.
- Any value but the three exact ones reads as High, `low` included.
- A new validator rule reports each of these, so an author hears of it long before a release.
- `backlog-manager add` and `modify` take `--security-impact=`. With an impact, `modify` and `retire` refuse an
  entry that has no UID, and name `normalise`. There is no option to take the impact off: an entry that is no security issue is retired as not fixed, with the reason (FR2).
- **Trade-off**: Correct over Simple, slightly. The second count is some ten lines, and without it a misplaced field passes a
  release. A separate file of security issues was the other choice. It was dropped because it would need keeping in step
  with the backlog.

### D2: Retiring keeps the impact, in the retired block
Retiring a security issue needs `--fixed` or `--not-fixed`. Either is refused on an entry with no impact. `--not-fixed` also
needs the note `retire` already takes, which is then the reason. The retired block gets one line, directly under its UID line:

`<!-- Security-Impact: High; fixed -->` or `<!-- Security-Impact: High; not fixed -->`

- It has the form of the UID and note comments that are already there. It is read only in that place, so body text cannot
  pass for it. The release check shows the block's note as the reason.
- A line there that does not read as one of the two counts as High and not fixed.
- The changelog's new validator rule reports such a line, and an unfenced line of that shape anywhere else in a retired block, as
  it does today for a stray UID comment. It does not stop a release, because body text may quote the form.
- A retire that stopped after writing the changelog is finished as today, by the command the validator prints. The outcome in the
  block stands, so the re-run needs neither option. One that differs from it is refused, naming the recorded one.

### D3: Closing a phase
- **Each finding by itself (FR3).** Task 312.3 made a round with a `declined` flag settle finding by finding, and a report
  that cannot be counted then stays open. A round with a `backlog` flag now takes that same route. This is one condition,
  not a second route. It asks for a flag on every finding, not only the security ones, which the skills already tell the
  author to give.
- **The entry must be a security issue (FR2).** The list of backlog UIDs the gate looks a flag up in now carries each
  entry's impact. A security finding deferred to an entry with none keeps the phase open, with a new route, `rate`. It is
  judged when the phase closes, so the order of flags and `--security` does not matter.
- **What `rate` tells the author.** The order becomes owner, flag, rate, fix. Two places turn a route into text:
  `owner_question` for `workflow-manager control`, and `CWF::Seal::_closure` for the commit. Both send a route they do not
  know to the owner or to flagging, so both learn this one, from one shared text: `continue`, with the `backlog-manager
  modify` command to run.
- `cwf-record-finding-resolution` refuses `backlog` for a report that cannot be counted, as it does `declined`, and for a
  security finding whose entry has no impact. The gate is what enforces the rule. This only says it sooner.
- **At the round limit** nothing changes: a deferred security finding is the owner's.

### D4: Finishing a task
When `j` closes, and at the squash, the gate looks at every `backlog` flag on a security finding in every round of every
phase of the task, its subtasks included. Each flag's UID must be a security issue in the backlog, or a retired block that
carries D2's line. The refusal names the finding and the UID, and says to rate, restore or retire it.
- Every round, because a finding deferred in round 1 is not flagged again in round 2. This also catches one that D3 judged
  before its entry was changed.
- It reads the backlog and changelog of the commit being judged, as the gate does now, or the working tree before there is one.
- A flag in a report that cannot be counted has no finding number. It counts as a security finding if its reviewer is the
  security one or the author marked it so.
- The rounds come from git: every record of flags that any commit of the task ever held under its directory. One that is now
  missing, its whole directory included, or that does not verify, refuses, names the round and says to restore it from git.
- A waiver of `j` does not clear this refusal. Nobody is stuck: retiring the entry as not fixed, with a reason, passes, and
  the release check then shows it.
- **What was closed stays closed.** The same gate judges a phase closing now and one closed earlier. Its two readings of
  the past (whether a phase is closed, and whether the previous task's squash verifies) say so, and get the old rule.
  Everything else gets the new one, so a caller that forgets to say is refused, not let through. The cost: a phase committed
  with `git commit --no-verify` reads as closed, though one of its security findings may have no answer. D4 checks the entries
  of deferred findings, not findings nobody flagged. That way round the commit hook exists today, and is stated as a limit.
- v2.1 tasks keep no seals and keep their present rule. New tasks are all v2.2.

### D5: One program, run by the hook or by hand
`cwf-release-check`, a helper script. A new part, `.githooks/pre-push.d/17-cwf-release`, hands it git's arguments and input.
- Hook: `cwf-release-check --pre-push -- <remote> <url>`, with git's lines on stdin. A release is a line whose *remote* ref is
  `refs/tags/v<n>.<n>.<n>` in ASCII digits, and whose object is not the null one (a deletion). With no such line it exits 0
  before doing anything else. The local ref does not matter, so `git push origin HEAD:refs/tags/v1.2.3` is checked.
- By hand: `cwf-release-check --release=<rev> [--remote=<name>] [--last=<rev>]`. `--remote` may be left out when there
  is one. `--last` is for projects whose releases have other names. A value that starts with `-` is refused, and git gets
  every value, the hook's URL included, where it cannot be read as an option.
- Both run the same check, the question included. So the agent can run it by hand to see the list, and is then refused for
  want of a terminal.
- It works on the clone it is installed in, as the dispatcher does, and drops the location variables git sets in a hook.
- **Trade-off**: Simple over Efficient. Every push starts one short Perl program more. The script holds all the logic, with no
  new library: only D1's reader and D2's are shared, and they belong in `CWF::Backlog`.

### D6: What is compared
For each release:
1. **Its commit.** One that is not a commit, or not in the clone, is refused.
2. **Its backlog.** Any issue rated Medium or High, or a backlog that records an impact and cannot be read, refuses the
   release (FR4).
3. **The last release**, from `git ls-remote --tags` on the URL being pushed to. Of the release tags there whose commit is an
   ancestor of this one, it is the highest version. A tag whose commit is not in the clone cannot be an ancestor, because a
   full clone holds all of them. A shallow clone does not, so it is refused, and so is any failure of `ls-remote`.
   The tag being pushed counts too if it is on the remote already (a moved tag).
   - No release tag on the remote: this is the first release. 4 and 5 are left out, and the check says there is nothing to
     compare. By hand it adds that a project which names its releases another way gives `--last`.
   - Release tags there, but none an ancestor, as after a rewritten history: 4 and 5 are left out too, but "nothing could be
     compared" is listed for the owner to confirm.
4. **The highest impact seen.** Every distinct version of the backlog in the last release and the commits since is read once.
   For each issue the check keeps the highest impact and a commit that held it. An issue is listed if that is higher than
   its impact in the release, or if it is gone from the release, unless the released changelog holds it as fixed. A version
   that cannot be read is listed by its commit. What came before it still counts.
   - Issues are matched by UID, which D1 requires. Two entries with one UID count as the higher.
5. **The changelog.** Retired blocks with D2's line that the last release's changelog lacks: fixed ones are printed, the
   others are listed with the reason. An issue found by both 4 and 5 is one line, with its highest impact and its reason.
   A changelog with no such line is not parsed and holds none, as is one that is absent. If one that has a line cannot be
   read, that is listed and nothing counts as fixed.
6. **The current backlog**, that of `HEAD`: issues the release lacks or rates differently are listed. If it records an
   impact and cannot be read, that is listed.

- **Trade-off**: Simple over Correct, slightly. Comparing each commit with its parents would name the commit that lowered an
  impact. Keeping the highest needs no parents, merges or duplicate rule, and misses only an impact lowered and later put
  back, which the release then refuses or discloses anyway.
- Highest version is not always nearest in history. As it is always an ancestor, the worst case is listing something an
  earlier release already showed.

### D7: What the owner sees and answers
One text for the whole push: refusals first, then per release the changes to confirm, the fixed issues, and the low-impact
issues as release-note lines.
- Any refusal: print it, exit 1, ask nothing. Nothing to list: exit 0, printing only fixed issues or a first release.
- Otherwise the text and the question go to the terminal together, through `CWF::IO::confirm_typed`, so redirected output
  cannot hide what is being confirmed. Typing `yes` passes; any other answer refuses.
- With no terminal, the text goes to stderr with the refusal.
- Titles, reasons and tag names go through `CWF::IO::display`. It leaves zero-width characters alone today, so its one set
  of characters is widened by the set `CWF::Common` already has, `$INVISIBLE_OR_UNASSIGNED`. That moves to `CWF::IO`, and
  `CWF::Common` passes it on, as it does `$LINE_BREAKING`. The cost: every other user of `display` also shows such characters
  as marks, the joiner in some emoji included. `_announce_warning` in `CWF::ReviewCapture` escapes for itself only because of
  this gap, so it uses `display` instead. This settles half of the backlog entry about `display`, which is cut down to
  its other half.
- The remote's URL is never printed, as it can hold a password. Git is run with an argument list, never through a shell.
- The answer is not kept. Pushing again asks again.

### D8: The agent is denied `git push --no-verify`
A rule in `TrustFiles`, the plugin that already denies the agent `cwf-seal waive`. It matches `git`, its options, `push`, then
`--no-verify` anywhere before the command ends.
- A `permissions.deny` rule in the settings was the other choice. The plugin was chosen because it is already on in every
  install, sees through quotes and a leading `sleep 1 &&`, and can say why. Its cost is that it allows the command if the hook
  itself fails. That fits FR10, which stops the plain form only.
- The owner's `!` commands and own terminal are not tool calls, so they are not affected.

### D9: The rating pass
The outcome is a file in this task's directory, `security-ratings.md`: one line for each entry with its UID, outcome, impact and
a short reason. A throwaway script writes the UIDs from the backlog and later checks that the two sets are equal, so no entry is
missed by hand. The owner confirms the security issues from that file before `backlog-manager` writes the impacts.

### D10: The three levels
In the glossary, as proposed here. What is rated is the harm if the issue is met in ordinary use of a release, not how hard it is to fix.
- **High**: someone the owner has not trusted can run code, or read or change private data, without the owner doing anything
  unusual. *Example*: a backlog title that is run as a shell command.
- **Medium**: the same harm, but only with an unusual setup or an action by the owner; or a protection the owner relies on can
  be passed without anyone noticing. *Example*: a review counted as passed when its report could not be read.
- **Low**: a second line of defence is weaker than stated, or the attacker already needs the power they would gain.
  *Example*: a check that reads a version number also accepts non-ASCII digits.

## System Design
### Component Overview
- **`CWF::Backlog`**: the field, the retired block's line, their readers and validator rules
- **`backlog-manager`**: writes both
- **`CWF::TaskState`, `CWF::Seal`**: D3 and D4, and through them what `workflow-manager control` says
- **`cwf-record-finding-resolution`**: D3's early refusals
- **`cwf-release-check`**: D5 to D7
- **`pre-push.d/17-cwf-release`**: a shell part that starts it
- **`TrustFiles`**: D8
- **Docs**: the glossary (terms, levels, and the "security finding", "settled finding" and "flag" entries); `plan-review.md`;
  the exec skills and the recorder's help, which point to "flag"; the backlog manager's skill and reference; `INSTALL.md`
  for the hook and the ways past it; `COMMANDS.md`; the `TrustFiles` section of `security-review.md` and the plugin's own
  header, for D8's rule and its limit; `versioning-standard.md`, which quotes the `last_released` pattern and defines a
  release; the retire step of `retrospective-extras.md`, which gives the command without D2's option

### Data Flow
1. A reviewer's security finding → the author adds a rated entry and flags the finding `backlog` → D3 lets the phase close
2. Later phases may change the backlog → D4 looks again when the task finishes
3. The owner pushes `v1.2.3` → git → dispatcher → `17-cwf-release` → `cwf-release-check`
4. It reads the pushed lines, the remote's tags, and the backlogs and changelogs from git → refuses, asks, or passes
5. The dispatcher's exit status accepts or refuses the whole push

## Interface Design
### `cwf-release-check` exit status
- `0`: may be published. `1`: refused, by the check or the owner. `2`: wrong arguments
- Any failure inside the check is a `1` with its cause, never a `0`

### New `backlog-manager` options
- `add`, `modify`: `--security-impact=Low|Medium|High`
- `retire`: `--fixed` | `--not-fixed`, the second with `--note` or `--note-file`

## Constraints
- `pre-push` runs once for each push URL. Run by hand, a remote with several is checked against the first
- `ls-remote` is a second connection, so a key with a passphrase and no agent asks twice
- CwF's git calls drop one-off settings (`git -c …`). A remote that needs one cannot be reached by the check, and the push is refused
- The dispatcher refuses a CwF part that does not match its recorded hash. A damaged `17-cwf-release` therefore refuses
  every push until repaired, as the commit hooks already do for commits
- A project with a `pre-push` file of its own in `.githooks/` keeps it. The installer warns that CwF's part does not run, and
  gives the line to add
- Tests use local bare repositories as remotes

## Decomposition Check
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [x] **Complexity**: Does this involve 3+ distinct concerns? Yes: the record, the gates, the check
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? The gates and the check share only D1

One signal: no subtasks. Build order: D1 and D2, D3 and D4, D5 to D7, D8, docs, D9.

## Validation
- [ ] Design review completed
- [x] Integration points verified: the gate's callers, the hook installer, the dispatcher's list and the deny plugin were read

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed. The differences are in f-, "Step Results".

## Lessons Learned
None beyond j-.
