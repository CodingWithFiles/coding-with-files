<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Plan type: requirements   Task: 280
     Plan revision: 0184217cbc97a30d35153ba22d3ac0833ac76d19   Run key: 0184217cbc97-1790105008
     Over cap: n/a
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- 1 scratch_parent is a different encoding: applied — Prior Art corrected; extract-vs-new left to design.
- 2 No canonical definition of active hours / human-wait: applied — FR6 adds one glossary entry; FR1, FR2 and FR5 point to it.

Misalignment review: requirements plan for Task 280

I read the plan and the alignment set: 18 entries, 0 dropped, 1 defect, which is that the `central-template-pool` applies-when text was truncated. The prior lens review was marked absent, and this is the first round on this file. For context I read the superseded chore-round misalignment report. Its four findings (per-type rows, the glossary rejection, missing in-repo prior art, and unnamed guidance sites) are all applied in the current file: FR1 has a static list and no splice, FR6 is present, Prior Art lists the in-repo mechanisms, and FR5 names the two guidance sites.

I checked the cited mechanisms against the tree. `CWF::TaskLayout::resolve` exists and has a `determined` flag. `find_git_root`, `path_contained` and `capture_git` are in `Common.pm`. `checkpoints-branch-manager show-history` exists. `SKILL.md:50` and `retrospective.md:9` are the variance guidance sites. The glossary rejection is at `.cwf/docs/glossary.md:510-518`. The ledger hook header (`.cwf/scripts/hooks/subagentstart-changeset-review-ledger:16-19`) scopes its own rejection to "the hook", so it is consistent with FR6's carve-out and needs no change. D4, D5 and D6 leave the existing fields alone.

Findings:

1. **Prior Art cites `CWF::Common::scratch_parent` as "already implements the dashified-root encoding", but its encoding is not the one the transcripts use.** `.cwf/lib/CWF/Common.pm:124` replaces only `/` with `-`, and `:125` puts `$SCRATCH_BASE/cwf` in front of the result. It is not a standalone encoder. The plan says the harness directory name maps both `/` and `.` to `-` (NFR4 "Path confinement"; the prior-art script's dot→dash fallback). Reusing it as written would resolve the wrong directory for any repo path that contains a `.`. That breaks R1, and it fails silently or reads as "transcripts missing". Fix: change the Prior Art bullet to say that `scratch_parent` is a similar but different encoding which must not be reused as-is. Or name the harness encoding as its own thing, and leave extract-vs-new to design.

2. **"Active hours" and "human-wait" become CwF vocabulary with no canonical definition.** The term appears in the `a-` and `j-` templates (FR1, FR2), in the retrospective skill and step doc (FR5), and in the measure's output. `.cwf/docs/glossary.md` is the terminology source of truth (alignment entry `.cwf/docs/glossary.md`) and has no entry for either term. FR1's one-line template definition and FR5's statement of the rule would then be two definitions with no single home, which is the drift the glossary exists to prevent. Fix: add a requirement, or extend FR6's glossary edit, so that the glossary defines "active hours", including the merge-not-sum rule and the human-wait exclusion. The template line and FR5 should then point to that entry rather than restate it.

The rest of the plan fits existing conventions and abstractions.

```cwf-review
state: findings
summary: Prior art presents scratch_parent's slash-only dash encoding as reusable for the harness transcript dir, which also dashes dots — wrong dir for dotted repo paths; "active hours"/"human-wait" enter templates and guidance with no canonical glossary definition
```