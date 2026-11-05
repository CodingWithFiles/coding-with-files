<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: requirements   Task: 303.1
     Window start: b5483df7a2be3983043e03b22730b36015be7136   Run key: b5483df7a2be-1791924905
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

Misalignment review, round 2, of `/home/matt/repo/coding-with-files/implementation-guide/303-feature-upgrade-cwf-in-place-and-migrate-task-docs-to-v22/303.1-bugfix-review-block-write-keeps-the-wf-files-utf-8/b-requirements-plan.md` (requirements).

**What I checked.** I read the current plan file, the round-1 misalignment report (its marker says reviewer misalignment), and the changeset. Only the plan changed. I read the alignment set: 18 entries, 0 dropped, 1 defect. The defect is that central-template-pool's `applies-when` text is cut short; it does not apply to this plan. Four entries apply: `docs/conventions/perl.md`, `docs/conventions/git-path-output.md`, `.cwf/docs/conventions/hash-updates.md` and `.cwf/docs/conventions/standing-requirements.md`. The standing requirements are copied word for word. I did not use the three source-history inputs, because the plan's own text was enough to answer this lens's questions. Of the 12 cited sources, 4 were not supplied (path cap). Nothing below depended on them. The owner decisions (explicit encoding model, all channels, strict/lenient split, replace/append) are owner-owned and I did not review them.

**Round-1 findings, checked against the current file:**
- Finding 1 (perl.md's PERL5OPT model replaced without being named) is fixed. FR12 and the Model decision now name both conventions and say the old rule is replaced, not kept beside the new one.
- Finding 2 (existing helpers not named) is fixed. FR8 lists `atomic_write_text`, `read_file_raw`, `read_json_file`, `read_regular`, `read_free_text_file`, `capture_git` and the local copies in helpers, and says none is left beside the new methods.
- Finding 4 (FR4 should cite git-path-output.md) is fixed. FR4 now refers to that convention instead of restating it.
- Finding 3 (reuse the existing validator) is only partly fixed. See below.

**Findings**

1. **FR11 still leaves room for a second, standalone scanner beside `CWF::Validate::PerlConventions`.** FR11 (and AC7) say a bypass "fails `cwf-manage validate` or `prove`" and need "a named bytes site with its reason".
   - The project already has a scanner for exactly this kind of rule. `.cwf/lib/CWF/Validate/PerlConventions.pm` runs on every `cwf-manage validate`. Its exemption sets live in the source and each entry carries a reason: `@GRANDFATHERED`, `%LINE_MODEL_EXEMPT`, `%PHASE_SET_EXEMPT`, and the per-call `%GIT_Z_CALL_EXEMPT`.
   - Its scan roots, `@SCAN_ROOTS`, are `.cwf/scripts` and `.cwf/lib/CWF`. A comment in the file notes that `t/` is not covered.
   - The "or `prove`" wording allows a separate test-file scanner with its own exemption list. That would be a second place where the same kind of rule is stated, and it could drift from the first.
   - Fix: make FR11 say the check is a rule in `CWF::Validate::PerlConventions`, and that the FR11 bytes sites are an exemption set there in the existing style (keyed on file and call, each with its reason). Covering `t/` then means extending `@SCAN_ROOTS`. AC7 can still use `prove` to seed the bypasses.

Nothing else is misaligned. NFR4 matches hash-updates.md.

```cwf-review
state: findings
summary: the bypass guard may still be built as a separate prove-time scanner with its own exemption list instead of a rule in the existing PerlConventions validator (whose scan roots would need extending to t/); the other round-1 alignment gaps are fixed
```