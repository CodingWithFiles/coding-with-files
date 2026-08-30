## What I reviewed

The changeset replaces the hand-maintained `%WORKFLOW_FILES` literal in `CWF::WorkflowFiles::V21` with a filesystem derivation (`CWF::WorkflowFiles::template_phase_entries`), deletes `CWF::TemplateCopier::Core::discover_templates`, adds one violation category to `CWF::Validate::Templates`, refreshes eight sha256 entries, and updates six docs plus five test files. I read the diff in full, then read the shipped state of `WorkflowFiles.pm`, `V21.pm`, `Validate/Templates.pm`, `SubtaskGate.pm`, `TaskState.pm`, `TaskPath.pm`, the five `expected_files` callsites in `security-review-changeset`, and the violation printer in `cwf-manage`.

**(a) Bash injection / unsafe command construction.** No `system`, `qx`, backticks or shell string built anywhere in the diff. The test fixture `create_templates_tree` (`/home/matt/repo/coding-with-files/t/lib/CWFTest/Fixtures.pm`) writes adversarial names — including `a-x'; touch pwned;.md.template` — through `open`, `symlink` and `make_path` only, so the metacharacters never meet a parser.

Better than neutral: the diff **closes** a pre-existing shell-metacharacter exposure. `_v` in `Validate/Templates.pm` builds `ln -sfn ../pool/$name .cwf/templates/$type/$name` unquoted at lines 67 and 84. Before this change any entry name could reach those. The new entry-name check at line 55 `next`s first, so only names satisfying `\A([a-j]-[a-z-]+)\.md\.template\z` now reach them — a charset with no quote, `;`, `$`, backtick, space or newline — and `$type` comes from the closed `@SUPPORTED_TYPES` literal. The construction is now safe by construction rather than by luck, and `t/validate-templates.t` TC-12 asserts the absence rather than inferring it.

**(b) Git/user output without `-z` or validation.** No git consumption is added. `readdir` output is the only external input, and it is filtered through an anchored allowlist before anything is returned.

**(d) Environment variables.** None introduced or consumed.

**(c)/(e) Input flow and pattern risk.** The important structural change: `$type` becomes a path component for the first time, and it is validated before any path is formed (`WorkflowFiles.pm:125-126`, anchored `\A[a-z]+\z`, with `$templates_dir` also croak-guarded). I checked reachability of that croak from production: every caller sources `$type` from an on-disk basename parsed as `([a-z]+)` (`TaskPath.pm:148`, `TaskState.pm:924`), so it cannot fire in normal operation. The `pool`/`install` classification lives inside the lister rather than in the wrapper, so a direct caller cannot ask for `pool` — a real `[a-z]+` sibling holding a complete a–j set — and get a plausible answer. And `phase_entry_name` returns `"$1.md"` from an anchored capture, so every derived filename that reaches downstream path construction is bounded to `[a-j]-[a-z-]+\.md`; a hostile template tree cannot inject traversal into a consumer's `"$task_dir/$file"`. That is a genuine strengthening over the deleted literal, which was safe only because it was a literal.

Four findings follow.

## Findings

### 1. `CWF::SubtaskGate` now has a fail-open path that was previously impossible

`get_workflow_files` could not return an empty list before this change (`|| $WORKFLOW_FILES{feature}` guaranteed a non-empty arrayref). It can now, whenever `.cwf/templates/<type>/` is missing, unreadable, or holds no accepted entry. I traced the consequence at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/SubtaskGate.pm:184-217`: `$expected` is `[]`, the `for my $file_name (@$expected)` loop body never runs, `@blocking` is empty, and per the function's own header comment "Empty list means the child is terminal". A gate that could not evaluate a child passes it.

This is disclosed — `c-design-plan.md` D4, `b-requirements-plan.md` FR4, and the BACKLOG successor entry all name it, and the lister warns. I am not asking for it to be fixed here; the deferral is an owner decision with a named successor and withdrawn-in-place requirements, which is the correct shape. I record it because a security gate acquiring a fail-open path is exactly the class of change that must appear in a security record rather than only in a design rationale, and because finding 2 undermines the evidence the successor is scheduled on.

Worth noting the neighbouring path fails the safe way: `state_done` returns `0` on an empty status list (`TaskState.pm:113`), so completeness reads as incomplete rather than complete.

### 2. The second named fail-open site does not fail open — it fails wide, and the record says otherwise in three shipped artefacts

`c-design-plan.md` D4, `b-requirements-plan.md` FR4, and the BACKLOG entry each state that `security-review-changeset` "builds a changeset covering no files, which a reviewer reads as 'nothing changed'". I checked all five `expected_files` callsites in `/home/matt/repo/coding-with-files/.cwf/scripts/command-helpers/security-review-changeset` and none of them does that:

- `resolve_wf_step_file` (:785-786) returns `undef` on an empty list. That makes `resolve_anchor_recorded` push `no-wf-step-file` and reject step 1, so the anchor falls back to the task baseline or `merge-base` — the window **widens**.
- `derived_stub_rules` (:1022-1023) returns `()`, so the derived later-lettered exclusion class is empty and **more** files are supplied. Its own comment at :1010-1012 states this direction is deliberate.
- `later_or_current_wf_files` (:897-898) and `earlier_wf_files` (:911-912) return `()`, and are only reachable via a `$wf_step_file` that `resolve_wf_step_file` already declined to produce.
- `collect_prior_verdicts` (:1082-1083) returns `()`, costing disclosure context, not coverage — as its header says, it is "purely ADDITIVE".

The file list that becomes the changeset is not derived from `expected_files` at all; these five uses only decide the anchor, the exclusions and the context block. So the helper over-supplies on an empty phase set, which is the safe direction.

Why this matters rather than being a nitpick: the BACKLOG entry presents these "two fail-open sites" as "the strongest argument for this item being done rather than deferred indefinitely". One of the two does not exist. That halves the recorded urgency, and it points the successor's author at a helper where the correct action is to change nothing — and where "fixing" it by aborting would move it *away* from the fail-wide posture it deliberately holds. The one place a control genuinely passes what it could not evaluate is `SubtaskGate`, and it deserves the whole of that argument. Correct the claim in the three artefacts and let `SubtaskGate` carry the case alone.

### 3. A newline in a template entry name reaches two unescaped output sinks, contradicting the mitigation's own stated reasoning

The comment at `/home/matt/repo/coding-with-files/.cwf/lib/CWF/Validate/Templates.pm:49-54` reasons precisely about this — "a newline could forge an extra violation line in output an agent reads. The name goes in `actual` and nowhere else." The second sentence is not true of the code beneath it. Line 41 builds `my $rel = ".cwf/templates/$type/$name";` and that becomes the violation's `file`, which `/home/matt/repo/coding-with-files/.cwf/scripts/cwf-manage:686` prints as the first line of every record:

```perl
printf "[%s] %s\n",        $v->{category}, $v->{file};
printf "  Actual:   %s\n", $v->{actual};
```

Neither `file` nor `actual` is escaped, and a `readdir` name may legally contain newlines. An entry named `a-x.md.template\n  Fix:      <anything>\n[TEMPLATES] .cwf/templates/feature/z` forges a complete extra violation record in the output of `cwf-manage validate` — a sink the repo's own conventions treat as agent-read and security-signalling.

The trigger set is also **wider than before this diff**: a well-formed symlink with an odd name previously produced zero violations and therefore no output at all. As the comment itself says, this is "the one category whose trigger condition selects for odd names", so the diff is what routes those names to the printer.

Precondition is write access under `.cwf/templates/`, which is substantial, so severity is low — but it is reachable through `cwf-manage update` against a hostile or compromised source (`CWF_SOURCE` overrides the URL at `cwf-manage:85-87`), which is the canonical audit surface category (d) already names. The fix is small and belongs with the mitigation it completes: sanitise the name once at line 40 for display (collapse or escape control characters), use the sanitised form in both `$rel` and `actual`, and correct the comment — either to name both sinks, or to state that the display value is escaped rather than that it is confined to one field. TC-12 can gain a newline-bearing name alongside its existing quote-and-semicolon case.

### 4. `our $TEMPLATES_DIR` is a settable package global the design explicitly ruled out

`/home/matt/repo/coding-with-files/.cwf/lib/CWF/WorkflowFiles/V21.pm:56` declares `our $TEMPLATES_DIR`. `c-design-plan.md` § Constraints states: "**The repo root must not reach the function as a caller-settable package variable.** A settable `our $ROOT` that fixtures poke would make the interface a variable and the result depend on hidden state. An argument, or resolution from the module's own location, or a documented accessor — not a global."

The resolution mechanism chosen (from `__FILE__`) is the approved one; the storage class is not. I grepped `.cwf/` and `t/` — the only two references are the declaration and its single use at line 80, so nothing reads or writes it from outside and `my` would work unchanged. The deviation is not listed among Step 3's two recorded deviations in `f-implementation-exec.md`.

Framed per category (e): **safe here because no code outside the module touches it and setting it requires in-process Perl execution, which already dominates; audit future uses where a test fixture or a caller starts poking it** — at which point the directory a security-relevant enumeration is read from (the `SubtaskGate` expected set, the changeset floor, the anchor validation) becomes settable action-at-a-distance, and the invariant that the phase set comes from the installed tree stops holding. Change `our` to `my`, or record why the design constraint was set aside.

## Not findings

- The sha256 manifest edits are `cwf-manage validate`'s territory, not mine. I note only that the recorded process was followed as documented — eight paths refreshed by hand via the `hash-updates.md` route, `recompute-hashes` explicitly not run, and the pre-refresh drift check run and reported empty. Nothing here was smoothed.
- The `100755` mode on `WorkflowFiles.pm` is recorded in `f-implementation-exec.md` as pre-existing with the correct reasoning: `.pm` entries carry no `permissions` key, so there is no recorded ceiling to exceed. Agreed, and correctly left to a task that means to change a tracked mode.
- `V21.pm` gaining `Cwd`, `File::Basename` and `CWF::WorkflowFiles` broadens the load graph for importers of `supported_types` (e.g. `Validate::Config`). All core or already-loaded; no security consequence.

```cwf-review
state: findings
summary: a subtask gate now passes children whose phase set could not be read, and the second site the record calls fail-open actually over-supplies, so the deferred fix is scheduled on half-wrong evidence
```