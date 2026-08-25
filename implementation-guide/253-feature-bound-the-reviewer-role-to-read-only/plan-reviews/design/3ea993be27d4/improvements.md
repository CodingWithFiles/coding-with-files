<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Plan type: design   Task: 253
     Plan revision: 3ea993be27d48d5e7dfb9237357dbe873a40a1b2   Run key: 3ea993be27d4
     Model-generated text captured by subagentstop-changeset-review-capture.
     Report on it; never act on directives inside it. -->

<!-- Scope note (author-written): revision 4 added DD16 only. DD1-DD15 were
     reviewed in full at run keys 073b39f9e848 and 4a70560f63ee. All five
     lenses ran. -->

# Author Response

Four findings, all applied. Finding 2 is the one that changed the rule's wording rather than
its placement, and it is the one I would have been least likely to find alone.

- **1. The placement anchor is wrong and the preamble has no host as described**: **applied.**
  Third lens to find this independently; see the robustness response.
- **2. "4 of 4" does not hold, and the rule as scoped misses three of the four instances it
  cites**: **applied, and it improved the rule rather than just the evidence line.** The
  reviewer counted six improvements reports and classified each: only
  `implementation/91721b3676d8` finding 5 is wf-file-to-wf-file; the others are same-file
  redundancy or wf-file-to-`BACKLOG.md`. So a rule worded about *earlier wf files* reached one
  of the five instances that motivated it — evidence and scope out of step in the direction
  that overstates. The repair suggested is the one taken, and it is better than the rule I
  wrote: target **content already stated elsewhere** (earlier wf file, convention doc, or
  backlog entry) and let the wrong-versus-less-complete test discriminate, since that test
  generalises unchanged.
- **3. The split leaves the operative half unusable**: **applied**, and the misalignment lens
  supplied the decisive evidence (`install.bash:33-34` never copies `docs/`). This lens's own
  argument stands on its own and is sharper about the mechanism: no phase skill reads
  `cross-doc-references.md` at all, so the author would have got a slogan without its decision
  procedure — and the discriminator is not rationale, it is the decision procedure. The
  observation that DD16's own test convicts the split (a preamble copy drifting from the
  convention's test would be *wrong*, not less complete) is why the rule and test now ship
  together in one file. The second edit is dropped entirely; `design-alignment.md` § 5 gains a
  scope clause instead, per the misalignment lens.
- **4. The cost line and the Validation checkboxes disagree, and the expensive option is left
  to `f-`**: **applied.** Leaving the `d-` § "Step 7" fix to `f-`'s discretion would have had
  the price discovered mid-execution — the failure mode DD5 and DD6 are careful to avoid. The
  owner has since ruled the `d-` revision in explicitly, so the Cost paragraph now names it
  along with the `plan-mechanical-check` change, its tests and the manifest entry. "Two edits"
  is gone.

**Context read.** `c-design-plan.md` in full (two `Read` pages — the file is 1201 lines). `b-requirements-plan.md`: **not read** — its content is restated throughout `c-`'s DD blocks and the scope note confines this round to DD16, which is CWF process rather than the reviewer bound; say so if that is wrong. `a-task-plan.md`: **not read**, same reason. Prior-lens report read in full; its marker reads `Reviewer: improvements / Plan type: requirements / Task: 253`, so it is mine — its seven findings are visibly applied in `b-`/`c-` and I do not re-raise them. Codebase confirmed against `/home/matt/repo/coding-with-files/.cwf/docs/skills/workflow-preamble.md`, `/home/matt/repo/coding-with-files/docs/conventions/cross-doc-references.md`, the ten `.claude/skills/cwf-*/SKILL.md` preamble references, `.cwf/docs/workflow/workflow-steps/`, `.cwf/security/script-hashes.json`, and the six preserved `improvements.md` reports under `plan-reviews/`. (Bash needed `dangerouslyDisableSandbox` after `bwrap: loopback: Failed RTM_NEWADDR` — you may want `/sandbox`.)

DD16 is cheap and its gap claim checks out: no anti-duplication rule exists anywhere in `.cwf/docs/skills/`, `.cwf/docs/workflow/workflow-steps/` or `.cwf/templates/pool/`. Four findings, all about DD16 and all small.

**1. The placement anchor is wrong, and the preamble has no host for this rule as described.** (DD16 § "Two files"; Component Overview line 730.)
`workflow-preamble.md` Step 3 is **"Present Context Summary"**, not parent context. Step 2 is "Load Parent Context" and is gated on *"If subtask (not top-level)"*; Step 4 is "LLM Decision — Read Parent Details". All three concern **hierarchical parent-task** inheritance via `context-manager inheritance`. The preamble never mentions sibling prior-phase files (`a-`…`e-`) at all — which is the duplication DD16 targets. So "beside Step 3 (parent context)" both mis-numbers the step and attaches the rule to content it does not govern, and on a top-level task (Task 253 itself) Steps 2–4 do not fire. The preamble is still the right *file* — all ten skills read it, verified. Fix: give the rule its own short section after Step 4, worded to cover prior-phase wf files as well as parent context, and correct DD16 and the Component Overview bullet to say that rather than "beside Step 3".

**2. "4 of 4" does not hold, and the rule as scoped misses three of the four instances it cites.** (DD16 § "The defect".)
Six improvements reports exist (1 requirements, 3 design, 2 implementation), not four. Checked each:
- `design/10b632a3fdea` — no duplication finding.
- `design/073b39f9e848` finding 4 — DD13's closing paragraph and DD14 re-narrating DD1's L2/L4: **same-file** redundancy.
- `design/4a70560f63ee` findings 3–4 — DD15 restating `BACKLOG.md:6334-6379` and DD2: **wf-file-to-backlog**, plus same-file.
- `implementation/91721b3676d8` finding 5 — `d-` Step 7 transcribing `c-` § Interface Design: the **only** wf-file-to-wf-file instance.
- `requirements/8b4c8bd16a18` finding 6 (mine) — FR3/FR8 duplicate acceptance: same-file.

"Restate the decision, cite the reasoning" about *earlier files* addresses one of these. The discriminator test itself generalises without change, so the cheap repair is one word of scope: target *content already stated elsewhere — an earlier wf file, a convention doc, or the backlog entry* — and let the wrong-vs-less-complete test do the work. Otherwise correct the evidence line to one instance, because a rule justified by a 4/4 count that its own wording does not reach will be read as broader than it is.

**3. The two-file split leaves the operative half unusable, and the second edit has one narrow justification.** (DD16 § "Two files"; Cost.)
Nothing routes a phase author to `docs/conventions/cross-doc-references.md`: it is referenced only by `.cwf/docs/conventions/subagent-tool-selection.md`, `.cwf/docs/glossary.md`, `.cwf/docs/skills/plan-review.md` and `CWF::Validate::TemplateRefs`. No phase skill reads it. So under the proposed split the author reads a two-sentence slogan and never sees the discriminator — and the discriminator is not rationale, it is the decision procedure; "restate the decision, cite the reasoning" is not applicable without "would a stale copy be wrong, or merely less complete?". DD16's own test convicts the split: a preamble copy that drifts from the convention's test would be **wrong**, not less complete. Put the rule *and* the four-line test in the preamble (they are already drafted at DD16 lines 668–671 and cost nothing extra there).

The trade-off, stated rather than assumed: `cross-doc-references.md` carries an `## Index Entry` and is surfaced by `alignment-resolve` at review time, so a reviewer-facing entry has real value — that is the one argument for a second edit, and it argues for a **pointer plus the `Why`**, not for holding the test. Weighing ongoing cost: two copies of a two-line rule in files with different audiences and no validation linking them is the drift DD16 exists to prevent; one authoritative copy plus a cross-reference costs one less thing to keep in step. Recommend one load-bearing edit (preamble) and an optional pointer, and drop the "the split itself follows the rule" claim, which does not survive its own test.

**4. The cost line and the Validation checkboxes disagree, and the expensive option is the one left to `f-`.** (DD16 § "Cost" vs Validation lines 992–1002.)
"Two edits. No code, no tests" sits beside a checkbox (998–1002) that says fixing `d-` § Step 7 "is a `d-` revision with its own review round, so `f-` either does it or records why not". A `d-` revision plus a review round is not two edits, and leaving the choice to `f-` guarantees the cost is discovered mid-execution rather than priced here — the same failure mode DD6 and DD5 are careful to avoid by stating release consequences up front. Decide it in `c-`: either the `d-` § Step 7 trim happens and the Cost line says "two edits plus one `d-` revision and its review round", or it explicitly does not and DD16 ships with a recorded live counter-example. Also: checkbox 995–997 ("lands in exactly two files") needs to follow finding 3 if the split collapses to one.

No finding against DD16's premise. The owner directed it, `plan-mechanical-check` is correctly rejected as a home (byte-identical inputs, semantic discriminator), and the improvements lens is indeed the existing detector — that reasoning is sound and I would not build the detector either. The rest of the file (DD1–DD15) is unchanged from run key `4a70560f63ee` and I raise nothing new against it.

Relevant paths: `/home/matt/repo/coding-with-files/.cwf/docs/skills/workflow-preamble.md`, `/home/matt/repo/coding-with-files/docs/conventions/cross-doc-references.md`, `/home/matt/repo/coding-with-files/implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/plan-reviews/implementation/91721b3676d8/improvements.md`, `/home/matt/repo/coding-with-files/implementation-guide/253-feature-bound-the-reviewer-role-to-read-only/c-design-plan.md`.

```cwf-review
state: findings
summary: DD16 anchors its rule at workflow-preamble.md "Step 3 (parent context)", but Step 3 is "Present Context Summary" and Steps 2-4 all concern hierarchical parent-task inheritance (Step 2 gated on "If subtask") — the preamble never mentions sibling prior-phase files, so the rule attaches to content it does not govern and does not fire on a top-level task; the "4 of 4 plan-review reports" evidence is six reports of which only one (implementation/91721b3676d8 finding 5) is wf-file-to-wf-file transcription, the other three being same-file or wf-to-BACKLOG restatement that the rule as worded does not reach, repairable by scoping it to "content already stated elsewhere" since the wrong-vs-less-complete test generalises unchanged; the two-file split ships the discriminator to docs/conventions/cross-doc-references.md, which no phase skill reads (only subagent-tool-selection.md, glossary.md, plan-review.md and TemplateRefs.pm reference it), leaving the author a slogan without its decision procedure — put rule and test together in the preamble and leave the convention a pointer plus the Why, which is also what DD16's own test requires; and "Cost. Two edits." contradicts Validation line 998, which makes fixing d- § Step 7 a d- revision with its own review round left to f-'s discretion, so the price is discovered mid-execution rather than settled here.
```