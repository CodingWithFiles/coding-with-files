<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: improvements   Phase: implementation-exec   Task: 325
     Window start: 92402724c22046f426a43902faa0f109a9a622c9   Run key: 92402724c220-1797428424
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- improvements-1: applied — minor; closure passes the name `all` (Simple)
## Improvements review: Task 325, implementation-exec (round 2)

**Prior round.** I read the improvements report for run key 4a8132ebc7a6-1797427663 (its marker says the improvements lens). Finding 1 is applied: the `all` spec now exists, `closure` makes one `changed_since` call, `seal_waiver` uses `all`, and the `squash` chain name, its `%FAMILY` entry and the ternary are gone. Finding 2 is applied: `CWF::Seal::work_specs` picks the specs, both `cwf-seal` and the producer call it, and `t/retrospective-round.t` `j_work` now runs `cwf-seal work 1 j`. Finding 3 was declined with a reason, and I am not raising it again.

**What I checked in this changeset.**
- **Seal.pm `bookkeeping_offenders`.** The new `diff --raw` mode check has no existing counterpart that reads a range. `Common::paths_differing_from_head` and `CommittedStore` check modes against HEAD or a tree, not between two commits. The `%seen` dedupe matches the idiom already used in `PhaseSetHistory.pm:598`, `Privacy.pm:718` and `SecurityReview.pm:497`.
- **`_j_masked_same`.** The index read (`cat-file blob :path`) cannot reuse `_blob`, which takes a commit. It does reuse `review_record_masked_hash`.
- **`Versioning::_json_same`.** There is no deep-compare helper anywhere in `.cwf/lib`, and it reuses `CWF::IO::is_str`.
- **`closure` round-limit guard.** It reuses the `$recs` already returned by `tip`, and needs no new read.
- **Tests.** `limit_rounds` factors out setup that was previously inline in one subtest so that two subtests can share it. The `sleep 1` before each round follows the precedent at `t/v22-rounds.t:406`.
- **Docs.** The retrospective-extras edit now links the prompt template instead of restating it. The glossary and security-review edits only extend existing lists.

Apart from the item below, the changeset adds nothing that duplicates existing code.

## Findings

1. **`closure` wraps the `all` specs in an arrayref when `changed_since` already accepts the chain name**
`.cwf/lib/CWF/Seal.pm:401` passes `$is_j ? [chain_specs($ctx->{rel}, 'all')] : $chain`. `changed_since` (`Seal.pm:335`) already does `ref $chain ? @$chain : chain_specs($ctx->{rel}, $chain)`, and since `all` is now a `chain_specs` name, `$is_j ? 'all' : $chain` gives the same result. The fix loses nothing.
Grade: Simple, minor

```cwf-review
state: findings
findings: 1
summary: prior improvements findings 1 and 2 are applied; only nit left is closure building the all-paths spec list by hand when changed_since already takes the chain name
```