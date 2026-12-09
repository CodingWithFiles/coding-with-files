# Risk-assess reviewer findings in the review reduce - Maintenance
**Task**: 320 (feature)

## Task Reference
- **Tracker ID**: internal-320
- **Task URL**: N/A (internal task)
- **Parent Task**: N/A
- **Branch**: feature/320-risk-assess-reviewer-findings-in-the-review-reduce
- **Template Version**: 2.2
- **Review Anchor**: 361187569a9ff3d9cf28d2260df6e5470cd4eb94

## Goal
Define ongoing maintenance, monitoring, and support requirements for Risk-assess reviewer findings in the review reduce.

## Monitoring
- **Weight warnings** from `cwf-record-finding-resolution` ("Author Response line is
  incomplete"). Occasional ones are a missed line; a run of them across tasks means the
  line form in `plan-review.md` is unclear.
- **Declined important findings.** Read their lines at each retrospective: the comparison
  should size gain and cost against doing nothing. A bare "not worth it" is the drift this
  task exists to stop.
- **Security findings** the author judges not real are `raised`, never declined; the
  helper's existing refusal enforces the declined case.

## Maintenance Tasks
- **If a reviewer agent changes its `Grade:` line**, update the weight words the helper
  accepts (`important|minor`) and the line form in `plan-review.md` together; the D6
  subtest in `t/limit-decision-agreement.t` pins both.
- **If a lens is added**, decide whether it is weighed (as here) or owner-settled (as
  privacy); the helper's `$lens ne 'privacy'` exemption is the one place this is coded.
- **Hash refresh**: the helper, `plan-review.md` and `glossary.md` are hashed; any edit
  refreshes `script-hashes.json` in the same commit.

## Common Issues
| Symptom | Cause | Fix |
|---|---|---|
| warning, "does not start with important or minor" | the line's reason omits the weight | rewrite the line as `- <lens>-<n>: <verb> — important\|minor; …` and re-run the flag |
| warning, "it says 'X', not Y" | the line's verb differs from the flag | fix the line or the flag so they agree, then re-run |
| warning naming a missing line | the flag was recorded before its Author Response line | write the line, re-run the flag |
| refusal on declining a security finding | unchanged rule: security findings are not declined by the author | `raised`, and put it to the owner |

## Status
**Status**: Finished
**Next Action**: /cwf-retrospective
**Blockers**: None identified

**See `.cwf/docs/workflow/phases.md#status-values` for valid status values**

## Actual Results
Monitoring signals, maintenance triggers and the common warnings with their fixes are
recorded above. Nothing needs scheduled work.

## Lessons Learned
None.
