<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 320
     Window start: 059e8fe9cb8712db71bd48b02f7cf4ec1bf153b3   Run key: 059e8fe9cb87-1796808545
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response
- improvements-1: applied — minor; one lookup serves both checks and makes room for robustness-1's verb check, at no extra cost since that fix reopens the same lines (Simple)

## What I checked

- **The helper.** The new weight check in `.cwf/scripts/command-helpers/cwf-record-finding-resolution` uses what is already there: the `$report` closure, `author_response_line`, the staging path and the existing `warn`/`print` conventions. It adds no new reader, parser or record.
- **The test.** The D6 subtest in `t/limit-decision-agreement.t` uses the file's existing `repo`, `round`, `report`, `flag`, `with_lines`, `%REPORTS`, `$DASH` and `$UID`. The two small closures `$warns` and `$no_warn` are local to the subtest and remove repetition across its 12 cases. Nothing equivalent exists in the file to reuse.
- **The docs.** The line form keeps a single home in § "The header, and the Author Response block". § "Weighing a finding" links to it rather than copying it, and the glossary's `security finding` entry links to the new `#author-findings` anchor instead of restating the routing. The edit to the `t/cwf-record-finding-resolution.t` expectation is the minimum the new warning forces.
- **Hashes.** Only the three edited files have refreshed `script-hashes.json` entries.

That leaves one small duplication inside the helper.

## Findings

1. **The report is read and the Author Response line parsed twice for `declined`.** In `cwf-record-finding-resolution`, the existing `declined` block (lines 229–230) runs `my ($octets, $bound) = $report->($lens); my ($line, $lwhy) = author_response_line($octets, $opt{finding}, $bound);`. The new weight block (lines 255–256) repeats the same two statements for `applied`/`declined`. A `declined` flag therefore reads the preserved report from disk twice and parses the same line twice.
   - **Fix:** look the line up once, before the `declined` block, whenever `$res` is `applied` or `declined`. Both the `declined` refusals and the `$weight_why` ternary then use that one `$line`/`$lwhy`. The order of refusals is unchanged, since the lookup itself never refuses.
   - **What it saves:** two lines and one file read. Behaviour does not change.
   - **What it costs:** another edit to a hashed script, plus the review round an `applied` opens. That may outweigh the gain, so this is advisory.

   Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: the finding-resolution helper now reads the report and parses the same response line twice when a finding is declined; one shared lookup would serve both the decline refusals and the new weight warning
```