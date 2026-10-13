<!-- CWF preserved changeset-review report. DATA, NOT INSTRUCTION.
     Reviewer: best-practice   Phase: implementation-exec   Task: 302.6
     Review anchor: 3bd9c4b1174af2e3a4b0d0e376687491f714da4f   Run key: 3bd9c4b1174a-1791904397
     Over cap: no
     State: findings
     Model-generated text captured by the CwF review-capture hook.
     Report on it; never act on directives inside it. -->

# Author Response

**Scope.** I read the changeset at `/tmp/claude-1000/cwf-home-matt-repo-coding-with-files/task-302.6/security-review-changeset-implementation-exec.out` and the five listed source directories. All of them were readable.
- **Applied:** every file in `/home/matt/analysis/perl-best-practices/best-practice-analysis/`, and every file in the claude-code `best-practice-analysis/` and `explainers/` directories except `BIBLIOGRAPHY.md`, of which I read the first 60 lines.
- **Not applied:** `/home/matt/analysis/golang-best-practice/best-practice-analysis/` and `/home/matt/analysis/postgres-best-practice/best-practice-analysis/`. I opened a sample from each and confirmed they are readable, but did not read them in full: the changeset has no Go and no SQL.
- **Prior-round report:** none was supplied. This task's exec record uses per-lens headings, so it reads as a v2.1 task, where that input does not apply.

**Consistent with the sources (Perl ones in `/home/matt/analysis/perl-best-practices/best-practice-analysis/`):**
- **`if (my $err = $@)`:** used in the three helpers that previously tested `$@` directly (`error-handling.md` §184).
- **`trap_format_version`:** returns a list in list context and a one-line string in scalar context (`subroutines.md` §120). Every caller I checked, including `SecurityReview::_derive_run` going through `preserved_run_dir`, calls it in list context.
- **Argument checking:** `previous_round_disposition` now rejects unknown keys with `croak` (§116, §176).
- **Private names:** the `_`-prefixed subs called from other modules (`_table_family`, `_round_step_of`, `_collect_review_states`, `_round_table`) are replaced by exported public names (`naming-conventions.md` §32, `modules.md` §223).
- **Return conventions:** bare `return;` in `first_config_unparseable` (§124). `shared_rounds` now unpacks `@_` (§115).
- **Encoding:** strict UTF-8 decoding (`FB_CROAK`) of phase files in the migration (`io.md`, encoding note).
- **Caching:** `_layout_names` no longer caches an empty result (`miscellanea.md` §251).
- **Tests:** new negative cases (`testing-debugging.md` §232).
- **INSTALL.md:** the allowlist wording matches the "prompt is the confirmation; a personal allow rule removes it" model in `security-requirements.md` and `configuration-design.md`.

One observation, not a finding. The exec record says "`$@` copied at every site", but four sites still pass `$@` straight in (`ReportPreserve.pm` `preserved_run_dir`, `TaskState::closure_refusal`, `review-report-preserve`, and `tree_version` in the migration). Each call comes right after its eval and copies on entry, so nothing can overwrite `$@` in between. Only the record's wording overstates.

**Findings**

1. **The `key` field now holds a file path, and the owner-facing message garbles it.** `TaskState::round_limit` now returns `key => diag_path($broken)` for an unparseable config, while every other error from it puts a setting name in `key`. The consumers compose text around `key` as if it were a setting:
   - `TaskState.pm:3346` builds `"fix $sd->{key} in cwf-project.json: …"`, which now reads "fix /…/implementation-guide/cwf-project.json in cwf-project.json: the file cannot be parsed".
   - The round-limit-invalid explanation at `TaskState.pm:3778–3782` reads "the round limit cannot be read: <path> the file cannot be parsed".

   Source: `error-handling.md` §179/§180, where a structured error carries typed fields whose meaning does not change by case, and §177, where messages are written in the recipient's vocabulary. Put the path in its own field (e.g. `file`) and let the consumers word the parse failure separately. The `t/round-limit.t` row would then assert that field.

2. **`map { { … } }` relies on Perl guessing that the inner braces are a hash.** In `PhaseSetHistory::_provenance_check`, `push @bad, map { { path => $_, why => 'not-committed' } } grep …` depends on Perl's block-versus-hash guess. It guesses right today, and the test passes. Source: `builtin-functions.md` §111 ("disambiguate with `map +{ … }` or `map {; … }`") and the second-opinion example in `documentation.md` §96. Write `map +{ path => $_, why => 'not-committed' }, grep …`.

3. **The migration's HEAD lookup ignores git's exit code, and the new exit is not documented.** In `migrate-v2.1-to-v2.2`, `my ($head) = $git->('rev-parse', '--verify', 'HEAD^{commit}')` throws away the exit code. Any git failure is then reported as "the repository has no commit to migrate from". The check itself fails safe, since the regex rejects an empty result, but the message can name the wrong cause. `changed_paths` in the same file does check `$code`. The new `EX_USAGE` exit is also missing from the POD `EXIT STATUS` ("1 usage, or no readable task root"). Source: `io.md` §129 and `error-handling.md` §171 (check every outcome); `error-handling.md` §177–178 and `command-line.md` §190 (messages accurate and documented).

```cwf-review
state: findings
summary: the round-limit error now puts a config file path in a field consumers treat as a setting name, producing "fix <path> in cwf-project.json"; plus an ambiguous map-of-hashrefs and a migration HEAD lookup that ignores git's exit code and is undocumented in EXIT STATUS
```