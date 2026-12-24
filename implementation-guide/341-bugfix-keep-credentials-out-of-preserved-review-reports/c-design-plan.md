# Keep credentials out of preserved review reports - Design
**Task**: 341 (bugfix)

## Task Reference
- **Tracker ID**: internal-341
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: bugfix/341-keep-credentials-out-of-preserved-review-reports
- **Template Version**: 2.2

## Goal
Define architecture and design decisions for Keep credentials out of preserved review reports.

## Architecture Preferences
Composition over inheritance. Interfaces over singletons. Explicit over implicit.

## Key Decisions
### Existing code (from a-)
- `.cwf/privgrep/rules/` and `cwf-privgrep`: stay — a scanner rule does nothing where no
  scanner is configured (FR5), and it would also judge commits and messages.
- `CWF::Privacy`: changes — gains `fix_report`; `fix_clear` and its other callers stay.
- `CWF::ReportPreserve` (`preserve_lens`) and `review-report-preserve`: change — they call
  `fix_report` where they call `fix_clear` now; the preserve step also prints the notice.
  Its unused closure `$fixed` goes: nothing calls it.
- Their tests: change — new cases beside the existing ones.
- `security-review.md`: changes — one pointer in § Privacy (FR7), and the
  `copy-not-normalised` bullet (D5).
- Not named by a-, found here: `glossary.md` "preserved report" and `plan-review.md` ("What
  is committed is unread") change, as FR7 asks. `CWF::Seal` and `cwf-history-scrub` stay.

### D1: replace the credential, in a step for reports only
- **Decision**: a new pure function replaces credentials in a string. `fix_report` runs it,
  then `fix_clear`. The two report writers call `fix_report`; nothing else does.
- **Rationale**: both writers already clean a report through one function and refuse the
  report when that fails, so the new step needs no new stage, state or refusal.
- **Rejected**:
  - *Inside `fix_clear`*: a few lines less, but `cwf-history-scrub` runs that over every text
    blob, name and identity in a history. It would rewrite test fixtures and published
    examples without being asked, and its report would not say so.
  - *Scanner rules that refuse the seal*: fails FR5, and hostile input could cost a round.
- **Trade-offs**: Correct (no surprise rewrite) over Efficient, by about 10×.
- **Reach on text a reviewer did not write**: commits, messages, phase files and the history
  rewrite behave as before. The author's own text in a report is reached in one case: when
  the preserve step is run again it checks the whole kept report, so a credential in the
  Author Response refuses it (`copy-not-normalised`). It is refused, never rewritten.

### D2: match by the issuer's prefix, with a loose length
- **Decision**: a token is its prefix plus at least a minimum run of the token's characters,
  taken to the end of the run. Lengths are minimums because issuers change them: GitHub says
  its `ghs_` tokens are moving to a longer form that contains dots.
- **No boundary**: a prefix matches anywhere, whatever stands before it, so no list of
  escapes (`\n`, `%3D`, `\u003d`) is kept. Ordinary lower-case names can hold a prefix, as
  `disk_live_deployment` holds `sk_live_`. So every token must hold a capital or a digit
  after its prefix, and the `sk-ant-`, `sk-proj-`, `sk-svcacct-` and `sk-admin-` kinds both,
  since they allow hyphenated words.
- **Trade-offs**: Useful over Correct, by about 3×: a made-up placeholder of full length is
  replaced too, which costs a reader nothing; a token cut below the minimum is kept.

| Kind (as named in the report) | Prefix | Then at least | Checked against |
|---|---|---|---|
| AWS access key id | `AKIA`, `ASIA` | 16 of `A-Z0-9` | AWS IAM identifiers page; gitleaks |
| GitHub token | `ghp_`, `gho_`, `ghu_`, `ghs_`, `ghr_`, `github_pat_` | 20 of `A-Za-z0-9_`; for `ghs_` also `-`, and a dot between runs | GitHub credential types page; gitleaks |
| GitLab token | `glpat-`, `gloas-`, `gldt-`, `glrt-`, `glrtr-`, `glcbt-`, `glptt-`, `glft-`, `glimt-`, `glagent-`, `glsoat-`, `glffct-`, `glwt-`, `gljsrt-`, `glhcat-` | 20 of `A-Za-z0-9_-`, then up to two dotted parts of 2 to 9 of `a-z0-9` | GitLab token overview; gitleaks |
| Slack token (the browser's session cookie) | `xoxd-` | 20 of `A-Za-z0-9%+/=_-` | public guides to it: raw or URL-encoded |
| Slack token | `xox` + another letter + `-`, `xoxe.xox` + a letter + `-`, `xapp-`, `xwfp-` | 20 of `A-Za-z0-9-` | Slack tokens page; gitleaks |
| Anthropic API key | `sk-ant-` | 20 of `A-Za-z0-9_-` | gitleaks |
| OpenAI API key | `sk-proj-`, `sk-svcacct-`, `sk-admin-` | 20 of `A-Za-z0-9_-` | gitleaks |
| OpenAI API key (older) | `sk-` | 20 of `A-Za-z0-9`, `T3BlbkFJ`, 20 more | gitleaks |
| Google API key | `AIza` | 35 of `A-Za-z0-9_-` | gitleaks |
| Stripe live secret key | `sk_live_`, `rk_live_`, `sk_org_live_` | 10 of `A-Za-z0-9` | Stripe API keys page; gitleaks |

"gitleaks" is the default rule file of v8.30.1. The table states formats; no rule text is
copied.

### D3: find a private key by distance, not by layout
- **Decision**: two things are looked for, in one forward pass: *markers* and *key runs*.
  Neighbours at most 300 characters apart form a group. A group holding at least one marker
  and one key run becomes one placeholder, from its first item to its last.
  - A *marker* is `-----BEGIN … PRIVATE KEY-----` or its END, with any label of a few words
    before `PRIVATE KEY`, and with or without ` BLOCK` (which takes in PGP).
  - A *key run* is 40 or more base64 characters in a row, holding both cases and a digit. Key
    lines are 64 to 76 long; a hex digest has one case, and a long file path rarely a digit.
  - A BEGIN, a placeholder already there, or the opening line of a verdict block starts
    afresh, so a cut key cannot take the verdict with it. An END closes its group once the
    group holds a key run. So two keys side by side stay two, what follows a whole key is
    safe, and a sentence that names both markers does not shield the key after it.
  - If no END closed the group, a short base64 run that ends the next line goes too, when that
    line opens as the last key line did, digits aside: it is the key's last line.
- **Order**: keys are replaced before tokens, since a token's placeholder inside a key would
  split its group.
- **Rationale**: whatever stands between the pieces does not matter, so no list of layouts is
  kept. Quote marks, diff signs, line numbers, `path:12:` prefixes, escaped newlines, spaces
  for newlines, PEM and PGP headers, `...` and `[snip]` are all just short gaps.
- **Why 300**: the longest ordinary gap is a file path in front of each key line, as a search
  prints it; the longest report path in this repository is 282 characters.
- **Measured** with a prototype: 23 layouts replaced whole, the text before and after them
  and the verdict block kept, and a second pass changed nothing. Two of them come within
  300 characters only once their paths are shortened. The prototype, with D2's table, changed
  no near miss and none of the 4501 baseline reports. 70,000 key lines took 0.6 s.
- **Rejected**: a walk from the marker, line by line. It needs a list of every prefix and
  header, and each one missed leaves a whole key in place.
- **Trade-offs**: Useful and Simple over Correct, by about 3×: up to 300 characters of prose
  between a marker and a key run, or between two pieces of a cut key, go with it.
- **Not caught**, for the glossary's list: pieces of a key more than 300 characters from a
  marker and from the next piece, a prefix on each line included; a key wrapped at under 40
  characters a line; at the open end of a cut key, a fragment under 40 characters, except
  the last line described above.

### D4: the placeholder, and the notice read from it
- **Decision**: a credential becomes `[credential removed: <kind>]`, for example
  `[credential removed: GitHub token]`. After staging, the preserve step looks for
  placeholders in each kept report and prints, for each reviewer and kind, that the
  credential was removed and must be treated as exposed: rotate it, and check the text
  around it. It goes to stderr as a warning; the exit status is unchanged.
- **Rationale**: the hook usually does the replacing, before the preserve step runs. Reading
  the kept report needs no state between them, and still works on a re-run or when the
  scratch copy is gone.
- **Trade-offs**: Simple over Correct, by about 3×: a report that only quotes a placeholder,
  as a review of this code may, gives a notice for nothing.

### D5: a failed inspection refuses the report
- **Decision**: `fix_report` traps a fault in the credential function and returns
  `(undef, 'the credential inspection failed')`. It never passes on the fault's own text,
  which could hold part of the report. Both writers already refuse on that return, before
  writing.
- The cause word stays `scanner-broken`, since `fix_report` has one failure return. What it
  is said to mean widens to "the report could not be cleaned", in three places: the message
  for a refused reviewer, the cause's entry in the helper's help, and the comment above
  `preserve_lens`. The message for a scanner found broken before the loop is right as it is.
- `copy-not-normalised` gains "a credential" as a reason, in its message, its help entry and
  its bullet in `security-review.md`. The advice: take it out of the Author Response, or run
  a new round if it is in the reviewer's text.
- **Trade-offs**: Simple over a second cause word, by about 3×; the reason still names which
  part failed.

### D6: gitleaks (FR6)
**Answer**: no dependency and no optional hook-in. Use it as an independent check on our own
work, as this task did.
- Its default rules gave 2024 matches in this repository's task files. Every one was a CwF
  review run key matched by `generic-api-key`, so CwF would need its own rule set anyway.
- Over all history: 5073 matches, all from `generic-api-key`, none from a provider's rule.
- It detects and does not rewrite, so a match would still cost the review round (FR2).
- It is a separate binary on every install, against a core-Perl-only constraint; where it is
  missing, the install has no protection (FR5).
- Its provider rules are worth having as facts: D2 is checked against them.

A project that wants wider coverage can still run it, or a similar scanner, in its own CI.

### Technology Stack
Perl core modules only. No new configuration, option or environment variable.

## System Design
### Component Overview
- **`CWF::Credentials`** (new, `.cwf/lib/CWF/Credentials.pm`): the formats of D2, the rule of
  D3 and the placeholder. Pure: a string in, a string out. It knows nothing of reports. A
  module of its own because `CWF::Privacy` is about private places and terms, and a test can
  then make this part fail alone (AC4).
- **`CWF::Privacy::fix_report`** (new): `normalise_paths`, then credentials, then `fix_clear`,
  the last two repeated until the text stops changing. A small limit on the passes refuses
  the report when reached; `normalise_paths` settles in the same way.
  - Paths are shortened first because D3 depends on distance: otherwise a first pass can take
    the start of a key and leave the rest with no marker.
  - Credentials come before the scanner's terms because a term inside a token could break its
    shape and leave the rest behind. They are looked for again because replacing a term can
    change a distance.
- **`CWF::ReportPreserve::preserve_lens`**: calls `fix_report`.
- **`review-report-preserve`**: its one cleaning closure calls `fix_report`; prints D4's notice.
- **Docs**: the glossary entry holds coverage, limits and reach; the other two point to it.

### Data Flow
1. A reviewer hands back a report → the hook calls `preserve_lens` → `fix_report` → the
   cleaned text is written, or the report is refused and the reason logged.
2. The preserve step cleans the scratch copy the same way and compares it with the kept
   report; it also cleans the kept report again and refuses it if that changes anything.
3. It stages the reports, prints any notice, writes the round record and seals.

## Interface Design
- `CWF::Credentials::redact_credentials($octets) -> $octets`.
- `CWF::Credentials::removed_kinds($octets) -> @kinds`: the kinds whose placeholder is
  present, each once. Only a name from the table, or the fixed words `unknown kind`, is
  returned, so report text never reaches the output through it. The second is for a
  placeholder altered later, as when an issuer's name is also a private term.
- `CWF::Privacy::fix_report($root, $octets, locs => …, state => …) -> ($octets, undef)` or
  `(undef, $why)`: the contract of `fix_clear`. Idempotent as a whole, because the preserve
  step runs it again on the kept report and refuses any change. Every sample is tested for it
  through both steps, with one whose paths cross D3's distance when they are shortened.

## Constraints
- Output routes (NFR4a): neither the preserve step nor the classifier prints report text,
  only verdicts, counts and fixed causes. The new code adds D4's kind and D5's fixed reason.
- The kept report is final once sealed, so all replacement happens before the first write.
- Run time must stay in proportion to the report's length, whatever it holds.
- New and changed shipped files update their recorded hashes in the same commit.
- Test samples are assembled at run time, so no file holds one.

## Decomposition Check
Review these signals to determine if this task should be broken into subtasks:
- [ ] **Time**: Will this take >1 week? No
- [ ] **People**: Does this need >2 people working on different parts? No
- [ ] **Complexity**: Does this involve 3+ distinct concerns? No
- [ ] **Risk**: Are there high-risk components that need isolation? No
- [ ] **Independence**: Can parts be worked on separately? No

## Validation
- [ ] Design review completed
- [x] Integration points verified: both writers' calls, the refusal route and the output
      routes were read in the code

## Status
**Status**: Finished
**Next Action**: /cwf-implementation-plan
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Built as designed, with one more row for Slack's session cookie, found in f-'s review.

## Lessons Learned
The prototype answered questions that three rounds of reading had not: which key layouts occur, and what a rule costs.
