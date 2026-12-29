<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: implementation-exec   Task: 349
     Window start: b98f3e817c795bbc7129184aa7921245f0dfdde9   Run key: b98f3e817c79-1798542895
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; same fix as improvements-1 (Correct)
- misalignment-2: applied — minor; "Weighing a finding" links the rule to the convention file (Simple)
- misalignment-3: applied — minor; the index summary names the rule, within its 200 characters (Useful)

I read the changeset and the alignment set in full, then checked the edited files in place: the standing-requirements convention, the improvements plan reviewer, "Weighing a finding" in `plan-review.md`, and the standing-requirements test. I also read this task's implementation record and the documents that link to "Applying the model".

**Degradation of the alignment set**: its header shows `dropped: 0` and `defects: 1` (`central-template-pool`, applicability condition truncated). The visible part covers edits to templates and to phase sets. This change does neither, so I don't expect the cut to hide anything, but the condition was not seen whole.

**Entries that apply, and what I found**
- `.cwf/docs/conventions/hash-updates.md`: followed. All three edited files the manifest lists have a refreshed entry in the same change, no recorded permission changes, and the plan lists the manifest as a supporting change. I have no Bash, so I did not recompute the digests. `cwf-manage validate` is the gate for that, and the implementation record says it is OK.
- `.cwf/docs/conventions/standing-requirements.md`: followed. The rule is stated in full once in CwF's documents, and it reaches new tasks through the existing splice and comparison. No new mechanism was added.
- `.cwf/docs/conventions/subagent-tool-selection.md`: followed. The reviewer's tool grant and read instructions are unchanged.
- `.cwf/docs/glossary.md` and `docs/conventions/cross-doc-references.md`: see finding 2.
- `docs/conventions/design-alignment.md`, `docs/conventions/perl.md`, and the git-path, tmp-path, worktree, session and shell entries: not triggered. Nothing is renamed or added by name, and no `.cwf/` Perl changes.

**Checked and not raised**
- The links to "Applying the model" from `requirements.md`, `design.md`, `retrospective.md` and `cwf-agent-shared-rules.md` still find what they describe.
- The new reviewer text replaces the per-type simplicity questions rather than sitting beside them.
- "Weighing a finding" question 4 still ends with a sentence on a fix more complex than its problem. That applies the rule at a decision point, so I do not count it as a second statement of it.

## Findings

1. **The new test assertions hand-roll section extraction that the same file already has a helper for**

   In `./t/template-copier-standing-requirements.t`, TC-Q (lines 169 and 172) pulls out `## Standing Requirements` and `## Applying the model` with its own regexes. `section_of($path, $title, $level)` at line 105 does this through `cwf-markdown-reader`, and its comment says it extracts the section "the same way the helper extracts it". TC-J's comment (lines 420-424) records why the file uses the reader rather than scanning for `## `.

   There is also a small gap in what the test proves. The first regex runs to the end of the file, not the end of the section. If a section were later added after the block and the rule moved into it, the assertion "in the block every new task is given" would still pass, although new tasks would no longer receive the rule.

   Fix: use `section_of("$REPO/$CONVENTION")` and `section_of("$REPO/$CONVENTION", 'Applying the model')`. This is shorter and tests the text that is actually spliced.

   Grade: Correct, minor

2. **"The solution-size rule" is used as a name in `plan-review.md` with no link and no definition**

   `./.cwf/docs/skills/plan-review.md` line 909 replaces a self-contained sentence with a reference to "the solution-size rule". That label is not in the glossary, and it is not in the block itself, where the rule is titled "A solution no more complex than its problem". A reader who has only a task's requirements file open cannot match the two by name. The nearest link in the paragraph goes to "Applying the model", which sends the reader on to "the block below".

   `docs/conventions/cross-doc-references.md` asks for new references to be markdown links whose text identifies the target.

   Fix: link it at line 909, using the rule's own title as the text or beside the label. The convention file has two headings that slug to `standing-requirements` (its H1 and the H2 block), so the block's anchor is `#standing-requirements-1`. Linking to the file without an anchor avoids depending on that suffix.

   Grade: Simple, minor

3. **The convention's index summary still describes only the four objectives**

   The change updates the introduction of `./.cwf/docs/conventions/standing-requirements.md` (lines 11-12) to say the block also holds the solution-size rule. The `**Summary**` at line 4 was not updated. `alignment-resolve` hands that summary to the misalignment reviewers as the description of what a change is judged against (`.cwf/docs/skills/alignment-review.md`), so the index does not tell them that the file now holds the rule on precedent. The set supplied for this review shows the old summary.

   Fix: mention the rule in the summary, and shorten the rest to make room. The field is cut at 200 characters and the current text is already close to that, so appending would produce a `summary-truncated` defect. The manifest hash needs refreshing in the same commit.

   Grade: Useful, minor

```cwf-review
state: findings
findings: 3
summary: reuses the existing splice and comparison, but new test assertions hand-roll section extraction the file already has a helper for, the solution-size rule is named without a link or definition in the finding-weighing text, and the convention's index summary does not mention the rule; all minor
```