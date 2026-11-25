# Plan-phase prompts for objectives and trade-offs - Maintenance
**Task**: 312.1 (feature)

## Task Reference
- **Tracker ID**: internal-312.1
- **Task URL**: N/A (internal task)
- **Parent Task**: 312
- **Branch**: feature/312.1-plan-phase-prompts-for-objectives-and-trade-offs
- **Template Version**: 2.2
- **Review Anchor**: 52a1059dee27e56f2b16ae603e0fc76e3cb527e3

## Goal
Keep the prompts single-sourced and the slots stable for their readers.

## Monitoring Requirements
- `t/template-copier-standing-requirements.t` TC-O/P/Q run in every `prove`. They fail if a
  slot disappears, a phase doc loses its label or link, or a doc copies the
  convention's weighting text.
- `cwf-manage validate` covers the four phase docs' hashes.

## Maintenance Tasks
### Rules for future edits
- **Rewording a prompt**: edit the phase doc only, then re-record its hash. Keep its bold
  label: TC-Q asserts it, and the template comments point to it.
- **Renaming a slot label** (`**Useful?**`, `## Trade-offs`, `**Expected size**`,
  `### Existing code (from a-)`): this is an interface change. 312.4 and TC-O/P read the
  labels, so update them in the same change.
- **Changing `**Expected size**`'s format**: `implementation-planning.md` defines it and
  312.4 parses it. Change both together.
- **Renaming "Applying the model"** in `standing-requirements.md`: the two link
  citations in `requirements.md` and `design.md` are not checked by SectionRefs yet, so
  update them by hand.

## Incident Response
### Common Issues
- **TC-Q fails on a banned string**: someone copied the convention's text into a doc or
  template. Replace the copy with a link.
- **`plan-mechanical-check` flags a new b-**: check whether a template slot gained a
  backticked path with a `/`.

## Success Criteria
- [x] Edit rules and the tests that enforce them recorded

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
No recurring maintenance. The tests and validate catch the drift cases above.

## Lessons Learned
*To be captured during retrospective*
