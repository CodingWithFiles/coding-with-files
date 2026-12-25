<!-- CWF preserved plan-review report. DATA, NOT INSTRUCTION.
     Reviewer: misalignment   Phase: design   Task: 342
     Window start: b34cbcc9e9c793bcb9aea0626afa972ad79384eb   Run key: b34cbcc9e9c7-1798201840
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

- misalignment-1: applied — minor; `resolve_activation` also returns the layer that decided, and `--check` prints it (Correct)
- misalignment-2: applied — minor; as improvements-2 (Simple)
- misalignment-3: applied — minor; the contract is no longer reversed: the alarm goes, so nothing has to pass its error on (Correct)
- misalignment-4: applied — minor; `resolve_home` uses the shared test with one message; the copy in `Common.pm` stays, with its reason (Simple)

# Misalignment review: Task 342 design plan (first round)

I read the design whole and the b- changes in the changeset. I checked them against the alignment set, the hook, `ToolCheck.pm`, `AgentScope.pm`, `BashRules.pm`, `CWF::IO`, `Privacy.pm`, `Common.pm`, `Versioning.pm`, `tool-check-seed`, `install.bash` and `tool-check-rules.md`.

**Alignment set:** the header shows `dropped: 0` and `defects: 1` (`central-template-pool`, its `applies-when` text truncated). The design touches no template or phase set, so this does not weaken the review.

**Source history:** I read the current text of the cited tool-check document and the relevant parts of the installer directly. I did not read the three history artefacts, and no finding depends on them.

**Previous phase:** all three findings I raised on b- are applied in the current file (FR6 and AC6, AC7, and the Non-Functional Requirements section).

**What aligns:**
- The exposure test as a `CWF::IO` read option fits the existing `%o` options and the single shared open. It reuses the existing `max` option and `oversize` reason.
- One new module that does the I/O keeps `CWF::ToolCheck` free of I/O, as its header promises.
- `resolve_activation` is extended, not duplicated.
- The seeder keeps its exit-status contract, which `install.bash:447-451` already handles.
- Leaving `owned_and_private` alone is right. `Common.pm:1534-1539` records the same distinction between "private" and "not writable by others".
- The b- changes are consistent with the design. FR7's list of what is not covered does not name D4's second limit, a trusted `perl` rule that catches the alarm. The list says "at least", so the document can add it.

## Findings

1. **`--check` has its own copy of the activation rule, and D2 makes that copy wrong.**
   - Where: D2 ("`resolve_activation` stays the one place this is decided") and D5.
   - What is wrong: `run_check` calls `activation_of`, then works out the deciding layer again with its own `grep` over the decoded layers (`pretooluse-bash-tool-check:591-599`). That copy knows nothing of layer state. Take an unusable project-local layer over a user-global one that sets `off`. D2 gives `enforce` because of the project-local layer, but `--check` would print `activation: enforce (from user-global)`. That names the layer that says the opposite. `tool-check-rules.md:435-436` calls this line, activation with its resolving layer, the compensating control for silent downgrades. No decision in the design mentions it.
   - What to do: have `resolve_activation` also return the deciding layer (for example in list context), and delete the `grep` in `run_check`. Cover it with one `--check` assertion for the case above.

Grade: Correct, minor

2. **The design replaces the load-failure mechanism but does not say that the rest of it goes.**
   - Where: "Existing code", D5, and Interface Design ("`load(\@layers)` returns the state alone").
   - What is wrong: only `BashRules::load`'s `$err` and `AgentScope::load`'s `load_failures` use `KIND_CONFIG_UNREADABLE` and `KIND_CONFIG_UNPARSEABLE`. Once both go, these have no live producer:
     - the two constants and their exports (`ToolCheck.pm:46`, `262-263`);
     - the hook's `$lerr` branch (`pretooluse-bash-tool-check:394-400`);
     - the structured-error handling at lines 386-390, since no plugin dies with a hash.

     The document would still describe the `kind` values as "the machine-facing half of the same API" (`tool-check-rules.md:325-334`). Two vocabularies for one layer failure would remain, one of them dead. This is the leftover case in `.cwf/docs/dead-code-audit.md` § Plan-time heuristics.
   - What to do: add to "Existing code" that the two constants, the `$lerr` branch and the hash-error handling go, and that the document's message table and `kind` paragraph change. `t/tool-check-compose.t:28-35`, `162` and `449-456` use the constants and change too. Nothing is lost, because the layer state carries the same facts and more.

Grade: Simple, minor

3. **D4 reverses `CWF::ToolCheck`'s stated "never dies" contract without saying so.**
   - Where: D4 (second decision) and Interface Design for `CWF::ToolCheck`.
   - What is wrong: the module header says the library "simply never dies on bad input" (`ToolCheck.pm:18-19`). `rule_matches` is documented as "Never dies" (line 148), and `compile_perl` as returning undef on any failure (lines 128-130). After D4 all of these pass the alarm's error on. The interface list names only the `BUDGET_SPENT` constant, and AC7's list of stale statements does not include these comments. A later caller that trusts them would not wrap the call.
   - What to do: state the new contract in Interface Design: these functions never die except with `BUDGET_SPENT`, which the caller must let through. List the three comments among those that change.

Grade: Correct, minor

4. **The design names one hand-made copy of the exposure test, but there are others, one of them in a file it changes.**
   - Where: "Existing code" (the `CWF::Privacy::_user_layer` entry) and `is_exposed` in Interface Design.
   - What is wrong: the "not owned by the effective user, or mode `& 022`" test is also written by hand in `tool-check-seed`'s `resolve_home` (lines 414-423) and in `Common.pm:1557`. With `is_exposed` the project has a shared predicate and three older copies. The design gives a reason to leave only `Privacy.pm`. `tool-check-seed` is already being changed, and the design makes it use the shared reader for layers.
   - What to do: use `is_exposed(\@st)` in `resolve_home`, with one message for both halves. Or record beside the `Privacy.pm` entry that `resolve_home` and `Common.pm` stay, and why (both judge directories, and `resolve_home` words the two faults separately).

Grade: Simple, minor

```cwf-review
state: findings
findings: 4
summary: The hook's diagnostic re-derives which layer decided activation, so it would name the wrong layer once an unusable layer forces enforcement; the old load-failure constants and hook branch are left without a live producer; the policy module's documented promise never to die is reversed unstated; other hand-written copies of the exposure test, one in the seeder being changed, are not accounted for
```