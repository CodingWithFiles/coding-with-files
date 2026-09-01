I read the changeset in full (all 5931 lines, six passes), the alignment set, and then went to the tree to check each entry whose `applies-when` is met.

## Degradation

The set's header reads `sources: 18 entries: 17 dropped: 0 skipped: 0 defects: 1 filtered: 1`. Two caveats on my coverage:

- `defects: central-template-pool (applies-when-truncated)` — the entry whose condition is most squarely met here (it carries the `phase_set` contract) reached me with its `applies-when` cut off mid-sentence. I judged applicability from the truncated text plus the file itself at `/home/matt/repo/coding-with-files/.cwf/docs/abstractions/central-template-pool.md`.
- `filtered: wf-phase` — an entry was withheld by the path pre-filter and I never saw its text. A convention named `wf-phase`, withheld from a changeset that is *about* workflow phase sets, is exactly the case where the disclosure matters: if its `Applies-to` glob is narrower than the files in which it could be violated, this review has a hole I cannot see into.

## What I checked and concluded

Entries whose condition is met: `hash-updates`, `standing-requirements`, `central-template-pool`, `decimal-hierarchical-numbering`, `structural-map-context-inheritance`, `glossary`, `commit-messages`, `cross-doc-references`, `design-alignment`, `perl`. Not met, and not checked: `session-hygiene`, `worktree-process`, `subagent-tool-selection`, `git-path-output` (no path-emitting git call is added or altered), `task-nesting` (nothing crosses the parent/child boundary differently). `tmp-paths` nominally matches on `t/**` but its substance is the CWF per-task scratch-path spec, not `File::Temp` fixtures, which is the suite's pre-existing idiom — not a divergence.

Where the change aligns, which is most of it:

- **`hash-updates`** is clean. All twenty changed hash-recorded files carry refreshed digests, `CWF::TaskLayout` is registered, and — correcting a flag the implementation-plan misalignment reviewer raised — its entry carries **no `permissions` key**, matching every sibling `.pm`. The refresh method (`sha256sum`, one digest per entry, old value asserted unique before substitution, `validate: OK` immediately after each of the three tranches) plus the explicit "this must not become a helper" is the convention's "surface, never smooth" position honoured rather than paraphrased.
- **`design-alignment` §3 rename audit** was actually performed. `CWF::TaskState::phase_set` has no surviving live reference outside `BACKLOG.md`/`CHANGELOG.md` (exempt) and in-file historical notes; `%PHASE_SET_EXEMPT`'s `TemplateRefs.pm` entry came out in the same commit as the calls it excused; §5's "new term → glossary" was honoured for all three new terms.
- **The off-set sink genuinely reuses an existing pattern rather than inventing one.** `my @OFF_SET; sub off_set_files` + `@EXPORT_OK` + advisory `log_msg` with no exit-code effect mirrors `CWF::Validate::SectionRefs` (`.cwf/lib/CWF/Validate/SectionRefs.pm:52,65-67`) and `cwf-manage:668-676` line for line. Deviation 2's claim of precedent is accurate.
- **`perl`**: `TaskLayout.pm` declares `strict`/`warnings`/`utf8`, core modules only; `V20.pm` gained the `=encoding utf8` it was missing.
- **`decimal-hierarchical-numbering`**: `task_type_of` sits in `TaskPath.pm` beside the two dirname readers already there rather than becoming a third file's copy, and its `[a-z]+`-vs-`(\w+)` disagreement with `parse_dirname` is stated in-file and carried on the backlog rather than silently introduced.
- The "single forward derivation, single inverse" claim for `phase_entry_name`/`phase_stem_of` holds under inspection: both are `[a-j]-[a-z-]+` (`.cwf/lib/CWF/WorkflowFiles.pm:122,152`), so the inverse cannot admit or reject a name the forward one disagrees about.

## Findings

**1. The glossary's `phase set` entry lost its `**See**:` line to a newly inserted term.** `.cwf/docs/glossary.md:606-619`. Three new sections (`layout`, `off-set`, `phase stem`) were inserted between the phase-set body and its trailing See line, so the line that reads `**See**: [wf](#wf), and .cwf/docs/abstractions/central-template-pool.md for the contract and its condition space` — unambiguously the *phase set* entry's pointer at its own contract — now terminates `## phase stem`, and `phase set` has no See at all. Every other term in the file ends with its own See line (19 of them: `:92, :122, :132, :142, :169, :234, …`). The cost is precise: a reader who arrives at `phase set` no longer gets sent to the C1–C5 condition space, which is the one thing the entry exists to route to. Cited against `.cwf/docs/glossary.md`. Hash-recorded, so the fix needs a `script-hashes.json` refresh in the same commit (`.cwf/docs/conventions/hash-updates.md`).

**2. The abstraction's "Where it is realised" still omits the new owner.** `.cwf/docs/abstractions/central-template-pool.md:27-43` continues to present `CWF::WorkflowFiles::template_phase_entries` as "the reader every **consumer of the phase set** goes through: status, enumeration, the subtask gate, the checkpoint anchor." After this task none of those four goes through it; they go through `CWF::TaskLayout`, which is recorded only at `:95-100`, as a sub-paragraph of the Task 264 leak. So the section a reader consults to answer "where does this live" points one layer *below* the owner — at precisely the route `@PHASE_SET_RULES` row 2 now makes a violation. CLAUDE.md's contract for an abstraction is that it names where it is realised *and* where it leaks; this task updated the second half only. Cited against `.cwf/docs/abstractions/central-template-pool.md` (the entry with the truncated `applies-when`).

**3. A fourth independent implementation of "render filesystem-derived text safely", with no reference to the three already shipped.** `CWF::TaskLayout::clamp_name` (`.cwf/lib/CWF/TaskLayout.pm:75-81`) joins:
- `CWF::SubtaskGate::_clamp_status` (`:309-316`) — collapse whitespace, truncate to 32;
- `alignment-resolve`'s `sanitise_label` (`:331-341`) — strip control bytes, collapse, cap, `(unnamed)` fallback, applied to **readdir-derived entry names**, on the identical "POSIX permits a newline in a basename" rationale;
- `security-review-changeset`'s `scrub_summary` (`:1296`).

`clamp_name` takes the *opposite* disposition — refuse outright, never render — and argues for it well in-file. I am not asking for a shared helper on three instances. The finding is that the divergence is unstated: the comment argues against escaping without acknowledging that a shipped CWF resolver normalises the same class of input for the same reason, so a fifth author has four precedents and no statement of which applies when. This task did the right thing for exactly this shape at `TaskPath.pm:505-530`, where the `parse_dirname` disagreement is named and pointed at the backlog. `R3`, per `.cwf/docs/conventions/standing-requirements.md`.

**4. New `§ "Heading"` citations, a form `docs/conventions/cross-doc-references.md:23-31` retired at Task 253** ("Author new references in the link form"; the `§` row is "retained for reading existing citations, not as a recommendation"). Three authored here:
- `.cwf/docs/glossary.md:565-567` — `[central-template-pool.md](../abstractions/central-template-pool.md) § "Where it leaks"`, where the preferred form is `[Where it leaks](../abstractions/central-template-pool.md#where-it-leaks)`. This is the one that matters: it is shipped and hash-recorded.
- `f-implementation-exec.md` Deviation 2 — `` `.cwf/lib/CWF/Validate/Workflow.pm` § `_collect_off_set` ``.
- `c-design-plan.md` — `` see `f-implementation-exec.md` § Review Disposition, robustness 2 `` — unquoted, so `CWF::Validate::SectionRefs` cannot check it either.

**5. Two imports left dead by the consolidation.** `.cwf/lib/CWF/TaskLayout.pm:40` `use File::Basename ();` — nothing in the module references it; the basename work belongs to `CWF::TaskPath::task_type_of`. `.cwf/scripts/command-helpers/status-aggregator-v2.1:17` `use File::Basename;` — its only caller was the deleted local `task_type_of`, and the surviving site at `:422` uses `split('/')`. Harmless, but this is residue the NFR3 derivation count cannot see, in a task whose measure of success is that the copies actually went away. `R3`/`R4`.

## A note on what I could not review against

Findings 1–5 are what the alignment set can reach. The changeset's own record states that the production code was deferred over the review cap at **both** exec phases, and this reviewer is the first to read `CWF::TaskLayout`, the `state_done` reshaping, the C4 change and the router default. My reading of them found no reinvention beyond finding 3 and no divergence from a set entry — but the misalignment lens is not the security lens, and the four NFR4 controls named in `g-testing-exec.md` still have no security reviewer's reading.

```cwf-review
state: findings
summary: glossary's phase-set entry lost its contract pointer to an inserted term; the abstraction's realisation list omits the new owner; a fourth untrusted-name clamp ignores the three already shipped
```