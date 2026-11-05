# Task 303.1 — per-site inventory for d- (CWF::IO conversion)

Built against the working tree on branch `bugfix/303.1-review-block-write-keeps-the-wf-files-utf-8`
(HEAD `559cbf83`). Line numbers are current-tree; every `file:line` was read, not inferred.
Design references (D1–D16) are to `c-design-plan.md`.

Method: a scratch Perl scan over `git ls-files .cwf/lib .cwf/scripts` (Perl by `.pm` or a
perl shebang; POD and `#` lines skipped), then each hit read in context. Backticks inside
message strings, regexes that match the word `open`, and `opendir` (not a D1 primitive)
are excluded. Statement continuations (`or die …` on the next line) are folded into the
site's first line.

Legend — **T/B**: T text (decode/encode), B bytes, B→T bytes read then decoded by the
caller. **D8**: `+P` the site gains `O_NOFOLLOW|O_NONBLOCK`, `-f` on the handle and the
short-read check it lacks today; `=P` it has them already; `n/a` not a file read.
**Step**: D16 step (3 lib, 4 scripts/hooks, 6a shell-spawn conversion, X a
`%IO_BYTES_EXEMPT` entry, M moves into `CWF::IO` as the helper itself).

## 1. I/O primitive sites in `.cwf/lib/CWF` and `.cwf/scripts`

### 1a. The D1 helpers themselves (move into `CWF::IO`, step 1/M)

| file:line | helper | becomes |
|---|---|---|
| `.cwf/lib/CWF/Common.pm:290-300` (open ×3 :293-295, `exec(@cmd)` :296) | `run_quiet` | `CWF::IO::run_quiet`, `exec { $cmd[0] } @cmd`, shares capture_cmd's child setup (D1) |
| `.cwf/lib/CWF/Common.pm:429-466` (pipe-open :429, child redirects :436/:438/:440, `binmode :raw` :457) | `capture_cmd` | `CWF::IO::capture_cmd`; scalar spawn failure dies (D6) |
| `.cwf/lib/CWF/Common.pm:779` sysopen, `:788` `binmode :encoding(UTF-8)` | `_append_line` | `append_text` (encode via `encode_text`, then one write) |
| `.cwf/lib/CWF/Common.pm:1460` sysopen, `:1471` binmode | `_read_regular` | `read_bytes`; gains `symlink`/`not-regular` reasons (today both read `unreadable`, :1461/:1465) |
| `.cwf/lib/CWF/Common.pm:1518` sysopen, `:1521` binmode | `_read_context_block` | `read_context_block` (moved) |
| `.cwf/lib/CWF/Common.pm:1625` `Encode::decode` (FB_CROAK, no LEAVE_SRC) | `_read_bounded_text` | `read_text(..., max =>)` |
| `.cwf/lib/CWF/ArtefactHelpers.pm:163` `utf8::downgrade`, `:178` `File::Temp->new`, `:183` binmode | `atomic_write_text` | `write_bytes` |
| `.cwf/lib/CWF/ArtefactHelpers.pm:45` open, `:50` decode | `read_json_file` | `read_json` (§2) |
| `.cwf/lib/CWF/ArtefactHelpers.pm:59-61` | `atomic_write_json` | `write_json` (§2) |
| `.cwf/lib/CWF/ArtefactHelpers.pm:19` `use File::Temp` | import | removed |

### 1b. Library sites (D16 step 3)

| file:line | what it does | T/B | proposed CWF::IO call | D8 protection | Step |
|---|---|---|---|---|---|
| `.cwf/lib/CWF/ActiveHours.pm:139` sysopen + `:143` binmode | streams a transcript `.jsonl` line by line (`read_entries`) | B→T per line | `read_bytes` then split; per-line `decode_text` in the existing `malformed` eval (:170) | `=P` (already NOFOLLOW/NONBLOCK/-f). Note: today streams; `read_bytes` slurps — transcripts are MB-scale, d- decides a `max` or accepts the slurp | 3 |
| `.cwf/lib/CWF/ArtefactHelpers.pm:237` | `compute_file_sha256`: slurp for sha256 | B | `read_bytes` (stays a function, D1) | `+P`. Callers hash install sources and destinations (`GitHooks.pm:171`, `cwf-apply-artefacts:567,574,575,664,670,722,1300`); `$dest` is guarded by `-f` (follows). Only `.claude/rules/cwf-*.md` are installed as symlinks (`cwf-apply-artefacts:126`), and those are not hashed. Keep the protection; `''` on any failure as today | 3 |
| `.cwf/lib/CWF/ArtefactHelpers.pm:281` | `record_digest`: `utf8::encode` if `is_utf8` before sha256 | T→B | `encode_text` — see §2 note on digests: unconditional encode is only digest-identical if every caller passes characters | n/a | 3 |
| `.cwf/lib/CWF/ArtefactHelpers.pm:289` | `read_file_raw`: slurp, dies | B | `read_bytes` (helper deleted, D1) | `+P`. Callers `cwf-apply-artefacts:535,620,729,731,1220,1231,1264,1268` read clone sources and repo destinations; none is an installed symlink (see :237 row) | 3 |
| `.cwf/lib/CWF/ArtefactHelpers.pm:601` | `_ledger_bytes`: `<:encoding(UTF-8)` slurp | T | `read_text`; `invalid-utf8` → undef (its "fails safe towards rewriting" contract, :598) | `+P` | 3 |
| `.cwf/lib/CWF/Backlog.pm:118` | `_read_bytes`: slurp BACKLOG/CHANGELOG, dies | B | `read_bytes` (deleted, D1); die on any `$why` | `+P`; `write_tree` already refuses a symlink (:597-599), so read and write agree | 3 |
| `.cwf/lib/CWF/Backlog.pm:161` | strict `decode` (FB_CROAK\|LEAVE_SRC) | T | `decode_text($bytes, $path)` | n/a | 3 |
| `.cwf/lib/CWF/Backlog.pm:588`, `:595` | `encode('UTF-8', serialize_tree…)` before write / round-trip compare | T→B | `encode_text` | n/a | 3 |
| `.cwf/lib/CWF/Backlog.pm:854` | `mint_uid`: `encode` title before sha256 | T→B | `encode_text` (now dies on a surrogate instead of substituting; UIDs are recorded in BACKLOG — identical for valid text) | n/a | 3 |
| `.cwf/lib/CWF/Backlog.pm:25` | `use Encode qw(decode encode …)` | — | removed | — | 3 |
| `.cwf/lib/CWF/Common.pm:102`, `:108` | `find_git_root`: backticks `git rev-parse` (common dir, toplevel) | B (path) | `capture_git({stderr=>'discard'}, …)` list form; path stays bytes (D3) | n/a | 3 |
| `.cwf/lib/CWF/Common.pm:267` | `resolve_head_sha`: backtick `git rev-parse HEAD` | B | `capture_git` | n/a | 3 |
| `.cwf/lib/CWF/Common.pm:1016` | `masked_free_text_ok`: `utf8::encode` for an octet length | T→B | `encode_text` inside `eval` → return 0 (a predicate; must not die) | n/a | 3 |
| `.cwf/lib/CWF/Common.pm:1683` | `read_free_text_file`: strict decode after `read_regular` (:1676) | T | `read_text(max => 65536)` (stays as policy, D1) | `=P` | 3 |
| `.cwf/lib/CWF/Common.pm:1752` | `capture_record_line`: `!utf8::is_utf8($octets)` guard | B | unchanged logic; **D11's "`utf8::` forms" would flag `is_utf8`** — see note N3 | n/a | 3 |
| `.cwf/lib/CWF/Common.pm:1885` list pipe-open + `:1887` `binmode :encoding(UTF-8)` | `md_section`: runs `cwf-markdown-reader section …`, reads lines | B→T | `capture_cmd({stderr=>'inherit'}, $MARKDOWN_READER, @argv)` + `decode_text`; child stdin becomes `/dev/null` and the git env scrub applies (both harmless) | n/a | 3 |
| `.cwf/lib/CWF/ContextInheritance/Core.pm:46` | `extract_headers`: plain `open '<'` (ambient layer) | T | `read_text`; `()` on failure as today | `+P` (wf files; regular) | 3 |
| `.cwf/lib/CWF/ContextInheritance/Core.pm:92` | `count_lines`: plain `open '<'` | T (count only) | `read_bytes` then count `\n` (no decode needed) | `+P` | 3 |
| `.cwf/lib/CWF/GitHooks.pm:134` | `file_has_line`: `read` first 4096 octets of a hook file | B | `read_bytes` then `substr(…, 0, 4096)`; **not** `max => 4096` (that would refuse a larger hook as `oversize`) | `+P`. Hook files under `core.hooksPath` may be user symlinks; the `-f $path` guard (:133) follows today. Decision needed: `follow => 1` or treat a symlinked hook as "line absent" | 3 |
| `.cwf/lib/CWF/MarkdownParser.pm:231` | `fence_unclosed`: `<:raw` slurp (ASCII rule) | B | `read_bytes`; keep the `(undef, "$!")` list contract via `$detail` | `+P` | 3 |
| `.cwf/lib/CWF/MarkdownParser.pm:400` | `has_section`: plain `open '<'` | T | `read_text`; 0 on failure | `+P` | 3 |
| `.cwf/lib/CWF/MarkdownParser.pm:426` | `find_field_line`: plain `open '<'` | T | `read_text`; `()` on failure | `+P` | 3 |
| `.cwf/lib/CWF/ReportPreserve.pm:478` | `compose_header`: `utf8::encode($text)` | T→B | `encode_text` | n/a | 3 |
| `.cwf/lib/CWF/ReviewCapture.pm:377` | lenient `Encode::decode` of the on-disk report before `classify_message` (decides whether to overwrite) | T | **strict** `decode_text` in eval; undecodable → `error`. Not in D5's list (D5 names only `SecurityReview:533/:608`) — note N4 | n/a | 3 |
| `.cwf/lib/CWF/ReviewCapture.pm:397` | `utf8::encode` if `is_utf8` before write | T→B | `encode_text` | n/a | 3 |
| `.cwf/lib/CWF/ReviewCapture.pm:64`, `.cwf/lib/CWF/SecurityReview.pm:32`, `.cwf/lib/CWF/TaskState.pm:23`, `.cwf/lib/CWF/WorkflowFiles.pm:21`, `.cwf/lib/CWF/Validate/SectionRefs.pm:49` | `use Encode` | — | removed | — | 3 |
| `.cwf/lib/CWF/SecurityReview.pm:58`, `:59` `pipe` ×2, `:67`/`:68` child dup, `:71` block exec, `:80`/`:83` `binmode :encoding(UTF-8)` | `classify_message`: feeds `$msg` to the classifier's STDIN and reads its STDOUT | T both ways | **No D1 primitive fits**: `capture_cmd` cannot feed stdin. Needs `capture_cmd(\%o{stdin => $bytes}, …)` or a named `%IO_BYTES_EXEMPT` entry — note N1 | n/a | 3 |
| `.cwf/lib/CWF/SecurityReview.pm:533` | lenient decode of a report, verdict parse | T | strict `decode_text`; failure → `error`, summary not transcribed (D5) | n/a | 3 |
| `.cwf/lib/CWF/SecurityReview.pm:608` | lenient decode of a preserved copy, verdict parse | T | strict `decode_text`; failure → `error` (D5) | n/a | 3 |
| `.cwf/lib/CWF/TaskContextInference.pm:310` | backtick `git rev-parse --abbrev-ref HEAD` | B→T | `capture_git({stderr=>'discard'}, …)`; branch name stays bytes for the TaskPath parse (ASCII) | n/a | 3 |
| `.cwf/lib/CWF/TaskContextInference.pm:337` | backtick `git worktree list` (no `-z`, no `--porcelain`) | B (paths) | `capture_git(…, 'worktree','list','--porcelain','-z')`; compared with `getcwd` bytes (D3) | n/a | 3 |
| `.cwf/lib/CWF/TaskPath.pm:1599` | backtick `git rev-parse --git-dir` | B (path) | `capture_git` | n/a | 3 |
| `.cwf/lib/CWF/TaskPath.pm:1604` | plain `open '<'` of `<git-dir>/cwf-current-task` (first line = task num) | T (ASCII) | `read_bytes` | `+P`. This is not `.cwf/task-stack` (CLAUDE.md § Task Stack); check whether the branch is still live before converting | 3 |
| `.cwf/lib/CWF/TaskStack.pm:219` | lock `sysopen` O_RDWR\|O_CREAT\|O_NOFOLLOW\|O_NONBLOCK + flock | B | unchanged — **`%IO_BYTES_EXEMPT`**: holds no text; non-blocking flock semantics differ from cwf-manage's lock (D7) | `=P` | X |
| `.cwf/lib/CWF/TaskState.pm:1509` | `finding_key`: `utf8::encode` if `is_utf8` before sha256 | T→B | `encode_text` (§2 digest note) | n/a | 3 |
| `.cwf/lib/CWF/TaskState.pm:2224` | `review_record_masked`: `utf8::encode` if `is_utf8` | T→B | `encode_text` (§2 digest note; feeds `:2340` sha256) | n/a | 3 |
| `.cwf/lib/CWF/TaskState.pm:5181` | `_read_lines`: plain `open '<'`, `()` on failure | T | `read_text`, split `/^/`; each of the five read-only callers (`:816`, `:854`, `:3059`, `:4349`, `:5238`) maps the reasons (D6). `:1913` is a sixth caller: `review_block_set` (:1892), which reads with `_read_lines` and writes with `_write_normalised` (:1933) — the AC1 defect, D16 step 2 | `+P` | 2/3 |
| `.cwf/lib/CWF/TaskState.pm:5554` | `_marker_digest`: `utf8::encode` if `is_utf8` | T→B | `encode_text` (§2 digest note) | n/a | 3 |
| `.cwf/lib/CWF/TaskState.pm:5764` open `<:raw`, `:5769` strict decode | `_read_normalised_for_write` | T | `read_text`; keep the croak messages | `+P` | 3 |
| `.cwf/lib/CWF/TaskState.pm:5799` | `_write_normalised`: `encode` + `atomic_write_text(mode=>'preserve')` | T | `write_text($p, $chars, mode => 'preserve')` | n/a | 3 |
| `.cwf/lib/CWF/Validate/Agents.pm:71` | `_scan_file`: plain `open '<'`, dies | T | `read_text`; die on failure as today | `+P` (`.claude/agents/*.md` are copied, not linked) | 3 |
| `.cwf/lib/CWF/Validate/Config.pm:61` | slurp `cwf-project.json` then `decode_json` (:67) | T (JSON) | `read_json`; any `$why` → the existing `(unreadable)` violation | `+P` (a symlinked config becomes a violation; the planning guard already treats it as irregular, `pretooluse-planning-write-guard:70`) | 3 |
| `.cwf/lib/CWF/Validate/Consistency.pm:167` fork pipe-open, `:170` child redirect, `:171` exec | `_current_branch` | B | `capture_git({chdir=>$git_root, stderr=>'discard'}, 'rev-parse','--abbrev-ref','HEAD')` (D1) | n/a | 3 |
| `.cwf/lib/CWF/Validate/Hooks.pm:104`, `:126`, `:145` | read hook/plugin sources for `SCOPE`/`PLUGINS`/matcher regexes | B | `read_bytes` | `+P` (already `-f && !-l` pre-checks; gains handle-level checks) | 3 |
| `.cwf/lib/CWF/Validate/Hooks.pm:188` | `_read_settings` slurp + JSON (:191) | T (JSON) | `read_json` | `+P` (pre-check `-f && !-l` at :187) | 3 |
| `.cwf/lib/CWF/Validate/PerlConventions.pm:678` | `open my $sink, '>', \$report` — in-memory handle for `Pod::Checker` | in-memory | **not covered by D1/D11**: `io_boundary` would flag it. Needs a `%IO_BYTES_EXEMPT` entry (in-memory, no file) — note N5 | n/a | X |
| `.cwf/lib/CWF/Validate/PerlConventions.pm:728` | `_slurp` | B | `read_bytes` (D1) | `+P` | 3 |
| `.cwf/lib/CWF/Validate/SectionRefs.pm:120` | lenient `Encode::decode` of a citing doc | T | `decode_text` in eval; failure → `@UNSCANNED` (a validator verdict, D5) | n/a | 3 |
| `.cwf/lib/CWF/Validate/SectionRefs.pm:217` | list pipe-open `git ls-files -z` | B | `capture_git(…,'ls-files','-z',…)` | n/a | 3 |
| `.cwf/lib/CWF/Validate/SectionRefs.pm:309` + `:313` binmode | runs `cwf-markdown-reader sections --json` | B→T | `capture_cmd({stderr=>'inherit'}, $reader, …)` + `decode_text` (§2 for :334) | n/a | 3 |
| `.cwf/lib/CWF/Validate/Security.pm:96` | slurp `script-hashes.json`, `decode_json` (:102) | T (JSON) | `read_json` | `+P` | 3 |
| `.cwf/lib/CWF/Validate/Security.pm:379` | `_sha256` slurp | B | `read_bytes`; `''` on failure | `+P` (hashed files are regular in a checkout) | 3 |
| `.cwf/lib/CWF/Validate/Security.pm:407` | `.cwf/version` `key=value` lines | T (ASCII) | `read_text` | `+P` | 3 |
| `.cwf/lib/CWF/Validate/Security.pm:434` | install-manifest slurp, `decode_json` (:439) | T (JSON) | `read_json` | `+P` | 3 |
| `.cwf/lib/CWF/Validate/TemplateRefs.pm:146` | list pipe-open `git ls-files -z` | B | `capture_git` | n/a | 3 |
| `.cwf/lib/CWF/Validate/TemplateRefs.pm:168` | `_slurp` | B | `read_bytes` (D1) | `+P` | 3 |
| `.cwf/lib/CWF/Versioning.pm:54` | `read_config`: plain `open '<'`, `decode_json` (:60) | T (JSON) | `read_json`; keep the die texts | `+P` | 3 |
| `.cwf/lib/CWF/Versioning.pm:299`/`:306`/`:308` | `bump_to`: `File::Temp->new` + `->encode` (no `->utf8`) + `print` with **no binmode** + rename | T (JSON) | `write_json($path, $cfg, mode => 'preserve')`. Today a non-ASCII config value is printed as characters to a layer-less handle (wide-char warning or Latin-1 bytes, depending on PERL5OPT) — the conversion fixes it | n/a | 3 |
| `.cwf/lib/CWF/Versioning.pm:338` | backtick `git rev-parse --abbrev-ref HEAD` | B | `capture_git` | n/a | 3 |
| `.cwf/lib/CWF/Versioning.pm:9` | `use File::Temp` | — | removed | — | 3 |
| `.cwf/lib/CWF/WorkflowFiles.pm:750` | strict decode after `read_regular` (:745) | T | `read_text(max => $PHASE_SET_READ_MAX)`; `invalid-utf8` → `malformed` as today | `=P` | 3 |
| `.cwf/lib/CWF/WorkflowFiles.pm:854` | `_parse_config_file`: plain `open '<'` + `decode_json` in eval | T (JSON) | `read_json`; any `$why` → undef as today | `+P` | 3 |
| `.cwf/lib/CWF/VersionRouter.pm:74` | `exec($script_path, @args)` | — | §3 (shell spawn) | n/a | 6a |

Library callers of the moved helpers (import change only; `read_regular` → `read_bytes`,
`atomic_write_text` → `write_bytes`, `append_record`/`append_diagnostic` unchanged):
`CommittedStore.pm:41,82`; `Common.pm:1335,1394,1590,1620,1676,1787`; `GitHooks.pm:152,377`;
`ReportPreserve.pm:372,381,540`; `ReviewCapture.pm:236,424`; `SecurityReview.pm:435,484`;
`TaskContextInference.pm:581`; `TaskStack.pm:87,569`; `TaskState.pm:1254,1726`;
`Validate/SectionRefs.pm:115`; `WorkflowFiles.pm:745`; `ArtefactHelpers.pm:499,509,579,589`;
`Backlog.pm:221,600`; `PhaseBaseline.pm:185` (`atomic_write_json`); `PhaseSetHistory.pm:685`
(`atomic_write_json`); `Validate/PerlConventions.pm:567,620`; `Validate/TemplateRefs.pm:71`.

### 1c. Script and hook sites (D16 step 4)

| file:line | what it does | T/B | proposed CWF::IO call | D8 protection | Step |
|---|---|---|---|---|---|
| `alignment-resolve:242` | `-f && open '<'` as a readability probe of an index source | — | `read_bytes` probe (or fold into the later `read_text`) | `+P` | 4 |
| `alignment-resolve:318` | `encode` + `atomic_write_text(mode=>0600)` of the scratch output | T | `write_text($out, render(), mode => 0600)` | n/a | 4 |
| `alignment-resolve:372` | `sanitise_label`: lenient decode unless `is_utf8` | T | `decode_text` in eval → defect; see note N6 (the file deliberately substitutes, :406 comment) | n/a | 4 |
| `alignment-resolve:406`, `:426` | lenient decode of frontmatter fields ("never a die") | T | as :372 — D5 says strict for text reaching a file; d- decides between strict+defect and keeping substitution | n/a | 4 |
| `alignment-resolve:565` | `changeset_is_block_only`: plain open, reads the context block header and end marker | T (ASCII) | `read_context_block` (it re-implements its first-line and end checks) | `+P` | 4 |
| `alignment-resolve:602` | readability probe of the changeset | — | `read_bytes`/`read_context_block` probe | `+P` (a `-f`/`-l` pre-check is at :597-600) | 4 |
| `alignment-resolve:633` | `<:encoding(UTF-8)` read of `a-task-plan.md` for the Baseline Commit | T | `read_text` | `+P` | 4 |
| `alignment-resolve:661` + `:665` | config slurp + `->utf8->decode` inside an eval | T (JSON) | `read_json` (§2) | `+P` | 4 |
| `alignment-resolve:91` | `use Encode qw(decode encode)` | — | removed | — | 4 |
| `backlog-manager:101`, `:611`, `:1258` | `encode('UTF-8', …)` to feed `parse_tree_string` / measure bytes | T→B | `encode_text` | n/a | 4 |
| `backlog-manager:27` | `use Encode qw(encode)` | — | removed | — | 4 |
| `best-practice-resolve:159` | `Encode::encode` + `atomic_write_text` | T | `write_text(…, mode => 0600)` | n/a | 4 |
| `best-practice-resolve:207` + `:214` | config slurp + `->utf8->decode` | T (JSON) | `read_json` (§2) | `+P` | 4 |
| `best-practice-resolve:273` | `<:encoding(UTF-8)` read of a-task-plan for Tags | T | `read_text` | `+P` | 4 |
| `checkpoints-branch-manager:20` | backtick `git rev-parse --show-toplevel` | B (path) | `capture_git` | n/a | 4 |
| `checkpoints-branch-manager:28` | backtick `git rev-parse --abbrev-ref HEAD 2>&1`, checks `$?` | B | `capture_git({stderr=>'merge'}, …)` list form, check `$code` | n/a | 4 |
| `context-manager.d/location:14` | backtick `… 2>&1` (keeps git's error text in the value, by design) | B | `capture_git({stderr=>'merge'}, …)` | n/a | 4 |
| `context-manager.d/version:76` | plain `open '<'` of a wf file, dies | T | `read_text` | `+P` | 4 |
| `cwf-apply-artefacts:382` | `<STDIN>` one line, interactive K/I/D/A prompt | T | **no D1 primitive**: `read_stdin_bytes` slurps to EOF and would hang an interactive prompt — note N2 | n/a | 4 |
| `cwf-apply-artefacts:514` | `<:raw` line read of a line-additive destination | B | `read_bytes`, split | `+P` (pre-check `-f`, :513) | 4 |
| `cwf-apply-artefacts:907-912` | `File::Temp->new` ×2 + `binmode :raw` + print, for `git diff --no-index` | B | **no D1 primitive for temp files**: `write_bytes` into a `tempdir`, or an IO temp helper — note N2 | n/a | 4 |
| `cwf-check-tree-symlinks:103` | lax `Encode::decode` of root paths from `@ARGV` | B (paths) | **drop** — D3: paths stay bytes | n/a | 4 |
| `cwf-checkpoint-commit:26` | `utf8::decode` every `@ARGV` element | T (message) / B (paths) | drop; `decode_text` only the why-text option where parsed (D3) | n/a | 4 |
| `cwf-checkpoint-commit:177` | `Encode::encode` the commit message for `system('git','commit','-m',…)` | T→B | `encode_text` | n/a | 4 |
| `cwf-checkpoint-commit:8` | `use Encode` | — | removed | — | 4 |
| `cwf-claude-settings-merge:164` | plain `open '<'` of hook sources for leading `# cwf-hook-*` directives | B (ASCII) | `read_bytes` | `+P` (pre-check `-f && !-l`, :163) | 4 |
| `cwf-claude-settings-merge:319` + `:324` | `read_settings`: `<:raw` slurp + `JSON::PP->new->decode` (Latin-1 chars) | T (JSON) | `read_json` (§2) | `+P` (dies "must be a regular file" at :316 already) | 4 |
| `cwf-claude-settings-merge:917` | `<:raw` slurp of settings(.local).json, substring search | B | `read_bytes` | `+P` (pre-check :916) | 4 |
| `cwf-claude-settings-merge:994-995` + `:716` | `->latin1` encode then `atomic_write_text(mode=>'preserve')` | T (JSON) | `write_json` (§2) | n/a | 4 |
| `cwf-detect-merges:43-47` | own fork/pipe/exec `capture_git` | B | `CWF::Common::capture_git` (D1); local sub deleted | n/a | 4 |
| `cwf-git-hook-dispatch:60`/`:62` | `binmode STDIN :raw` + slurp (git's hook stdin) | B | `read_stdin_bytes` | n/a | 4 |
| `cwf-git-hook-dispatch:94`, `:99`, `:108`, `:120` | `run_part`: `pipe`, child `open STDIN '<&'`, block `exec { $path }`, parent `binmode $w :raw` + print the input | B | **no D1 primitive** (stdin feed, inherited stdout/stderr): `run_quiet`/`capture_cmd` silence or capture output. Needs a stdin-feeding run primitive or `%IO_BYTES_EXEMPT` — note N1 | n/a | 4 or X |
| `cwf-markdown-reader:95` | strict decode of **every** `@ARGV` element (path operands included) | T/B | decode only the title operand (D3); path operands stay bytes | n/a | 4 |
| `cwf-markdown-reader:114` (`ensure_utf8`, called :83-85) | `binmode :encoding(UTF-8)` on STD handles unless a utf8 layer is present | — | `init_script()` | n/a | 4 |
| `cwf-markdown-reader:232` | `binmode STDIN :raw` for `-` | B | `read_stdin_bytes` | n/a | 4 |
| `cwf-markdown-reader:235` + `:266` | `<:raw` read + strict decode (local `read_file`) | T | `read_text` (D1) | `+P` | 4 |
| `cwf-markdown-reader:38` | `use Encode qw(decode)` | — | removed | — | 4 |
| `cwf-record-finding-resolution:43`, `:62`; `cwf-record-reviewers:32`; `review-report-preserve:89` | `binmode STD{ERR,OUT} :raw` before `pod2usage` (comment `cwf-record-reviewers:29-30`: Pod::Text pre-encodes) | — | drop if §8's check holds on the oldest Perl; else D4's `raw_handle` | n/a | 4 |
| `plan-mechanical-check:194` | `Encode::encode` + `atomic_write_text` | T | `write_text(…, mode => 0600)` | n/a | 4 |
| `plan-mechanical-check:322` | local `read_file`: `<:encoding(UTF-8)` slurp, undef+warn on failure | T | `read_text` (D1); `invalid-utf8` now fails where the lax layer substituted | `+P` | 4 |
| `plan-mechanical-check:63` | `use Encode` | — | removed | — | 4 |
| `plan-round-resolve:564` | `<:encoding(UTF-8)` read of the previous phase's plan | T | `read_text` | `+P` | 4 |
| `plan-round-resolve:753` | `<:raw` read of the plan for a byte compare against HEAD | B | `read_bytes` | `+P` | 4 |
| `plan-round-resolve:845` | `source_text`: `<:encoding(UTF-8)` read, falls back to HEAD content | T | `read_text` | `+P` | 4 |
| `plan-round-resolve:1099` | local `write_bytes` (returns 0 on failure) | B | inlined `eval { CWF::IO::write_bytes(…) }` (D1) | n/a | 4 |
| `security-review-changeset:2035` | `read_verdicts`: `<:encoding(UTF-8)` line read | T | `read_bytes`, then `decode_text` per line (303.1.2 FR5): a `Summary:` line that does not decode loses only its summary; a bad byte elsewhere keeps the file's decodable verdicts and adds `# note wf-undecodable <path>` | `+P` | 4 |
| `security-review-changeset:2246` | `encode_utf8` of the rendered context block | T→B | `encode_text` | n/a | 4 |
| `security-review-changeset:2317`, `:2318`, `:2321` | `git_check`: fork, silence, `exec('git', …)` | B | `run_quiet('git', @NO_HOOKS, @args)` (D1) | n/a | 4 |
| `security-review-changeset:2348` | `<:encoding(UTF-8)` read of a-task-plan for the Baseline Commit | T | `read_text` | `+P` | 4 |
| `security-review-changeset:979` | `atomic_write_text($out, $diff)` — diff body | B | `write_bytes` (D5: diff body never decoded) | n/a | 4 |
| `security-review-changeset:153` | `use Encode qw(encode_utf8)` | — | removed | — | 4 |
| `security-review-changeset:2290` | `scrub_summary`: a prior round's `Summary:` line handed to the next reviewers | T | the line arrives decoded (`read_verdicts`); `record_free_text_ok` (303.1.1) refuses it or it goes through the existing byte layer (303.1.2 FR5); the byte-layer table of `.cwf/docs/skills/cwf-agent-shared-rules.md` names `record_free_text_ok` | n/a | 4 |
| `review-report-preserve:398` | strict `decode` (FB_CROAK\|LEAVE_SRC) of each report before `verdict_summary` (303.1.1); a report that does not decode gives no summary | T | `decode_text` in eval | n/a | 4 |
| `security-review-classify:344` | `<STDIN>` slurp, classified (verdict) | T | `read_stdin_bytes` + strict `decode_text`; failure → `error` (D5) | n/a | 4 |
| `status-aggregator-v2.0:131-135`; `status-aggregator-v2.1:242-246` | `_git_line`: fork pipe-open + `exec('git', @args)` | B | `capture_git({stderr=>'discard'}, @args)` (D1) | n/a | 4 |
| `task-workflow.d/delete:184` | list pipe-open `git worktree list --porcelain` (no `-z`) | B (paths) | `capture_git(…, '-z')` (git-path-output convention) | n/a | 4 |
| `task-workflow.d/delete:303` | `<:encoding(UTF-8)` read of a-task-plan | T | `read_text` | `+P` | 4 |
| `task-workflow.d/delete:327` | lenient decode of commit subjects shown in a refusal | T (shown) | `display` (D9) | n/a | 4 |
| `task-workflow.d/delete:28` | `use Encode` | — | removed | — | 4 |
| `template-copier-v2.1:842` | `<:encoding(UTF-8)` read of a pool template | T | `read_text` | `+P` (`$pool_file` is resolved to `../pool/<file>` at :556, a regular file; the per-type entries are the symlinks) | 4 |
| `template-copier-v2.1:866-885` (`:867` open `>:encoding(UTF-8)`) | temp + chmod 0600 + rename of a new wf file | T | `write_text($dest_file, $content, mode => 0600)` | n/a | 4 |
| `tool-check-seed:188` + `:196` | `read_settings`: `<:raw` slurp + `->utf8->decode` | T (JSON) | `read_json` (§2) | `+P` (pre-checks :185-187) | 4 |
| `tool-check-seed:260-276` (`:260` sysopen O_EXCL, `:262` binmode) | `atomic_write`, with an `exclusive` mode that uses `link()` for no-clobber (:265-) | B | `write_bytes` covers the non-exclusive path; **the `exclusive` (link, refuse-if-exists) mode has no D1 equivalent** — note N2 | n/a | 4 |
| `tool-check-seed:293` | `->canonical->pretty->utf8->encode` | T (JSON) | `JSON::PP->new` (no `->utf8`) + `encode_text` (§2) | n/a | 4 |
| `tool-check-seed:636`, `:637` | `binmode STD{OUT,ERR} :utf8` | — | `init_script()` | n/a | 4 |
| `cwf-manage:138` | `read_version_file`: plain `open '<'` | T (ASCII) | `read_text` | `+P` | 4 |
| `cwf-manage:159` | `write_version_file`: plain `open '>'` (truncate in place; umask on create) | T | `write_text($path, …, mode => 'preserve')` | n/a | 4 |
| `cwf-manage:205` | list pipe-open `git status --porcelain -z` | B (paths) | `capture_git({chdir=>$git_root}, …)` | n/a | 4 |
| `cwf-manage:307`, `:319`, `:333` | list pipe-open `git tag -l` / `rev-parse` in the clone | B | `capture_git({chdir=>$clone_dir}, …)` | n/a | 4 |
| `cwf-manage:369` | update-lock `sysopen` O_RDWR\|O_CREAT\|O_NOFOLLOW + `flock LOCK_NB` | B | unchanged — **`%IO_BYTES_EXEMPT`** (D7) | `=P` (no O_NONBLOCK; `-l` refusal :365-366) | X |
| `cwf-manage:384` + `:389` | parse-check of `.claude/settings.json` | T (JSON) | `read_json` (any `$why` → the existing die) | `+P` | 4 |
| `cwf-manage:416` | sha256 of install-manifest | B | `read_bytes` | `+P` | 4 |
| `cwf-manage:627` | `tempdir(CLEANUP => 1)` for the clone | — | **no D1 primitive for temp dirs** — note N2 | n/a | 4 |
| `cwf-manage:1511` + `:1520` | slurp script-hashes + `JSON::PP::decode_json` | T (JSON) | `read_json` | `+P` | 4 |
| `cwf-manage:1571` | sha256 of each recorded file in `_apply_recorded_perms` | B | `read_bytes` | `+P` | 4 |
| `cwf-manage:19` | `use File::Temp qw(tempdir)` | — | per N2 | — | 4 |
| `hooks/pretooluse-bash-tool-check:161` + `:170` | `read_layer_file`: `<:raw` + `->utf8->decode`; states `absent`/`unreadable`/`unparseable` | T (JSON) | `read_json`; map `absent`→`absent`, `invalid-json`/`invalid-utf8`→`unparseable`, rest→`unreadable` | `+P` (pre-check :160) | 4 |
| `hooks/pretooluse-bash-tool-check:256` | `read_last_denied` (`$TMPDIR` state) | B | `read_bytes` | `+P` (pre-check :255) | 4 |
| `hooks/pretooluse-bash-tool-check:271` | `write_last_denied`: sysopen O_EXCL temp + rename, silent on failure | B | `eval { write_bytes(…, mode => 0600) }` | n/a | 4 |
| `hooks/pretooluse-bash-tool-check:287` | `command_hash`: `utf8::encode` if `is_utf8` | T→B | `encode_text` (§2 note) | n/a | 4 |
| `hooks/pretooluse-bash-tool-check:402` + `:403` | STDIN slurp + `JSON::PP->new->decode` (inside `run_hook`, wrapped by `eval` at :807) | T (JSON) | `read_stdin_bytes` + `decode_text` + `JSON::PP->new->decode`, inside the same eval (fail-open, D14) | n/a | 4 |
| `hooks/pretooluse-bash-tool-check:537` | `binmode STDOUT :utf8` (`--check`) | — | `init_script()` | n/a | 4 |
| `hooks/pretooluse-bash-tool-check:783` + `:786` | `registered_matcher`: settings slurp + decode | T (JSON) | `read_json` | `+P` (pre-check :782) | 4 |
| `hooks/pretooluse-changeset-review-capture:74` + `:77` | STDIN slurp + decode, inside `eval` (:73) | T (JSON) | `read_stdin_bytes` + `decode_text` + JSON, same eval | n/a | 4 |
| `hooks/pretooluse-payload-capture:106` + `:109` | config slurp + decode | T (JSON) | `read_json` | `+P` (pre-check :105) | 4 |
| `hooks/pretooluse-payload-capture:116` + `:118` | STDIN slurp + decode | T (JSON) | stdin rule (D4) | n/a | 4 |
| `hooks/pretooluse-planning-write-guard:71` + `:74` | `read_knob`: config slurp + decode | T (JSON) | `read_json`; `absent`→`off` (today `-e`, :69), every other `$why` → `enforce` (§6) | `+P` (pre-check :70 already fail-closes a symlink) | 4 |
| `hooks/pretooluse-planning-write-guard:113` | backtick `git rev-parse --show-toplevel` | B (path) | `capture_git({stderr=>'discard'}, …)` | n/a | 4 |
| `hooks/pretooluse-planning-write-guard:129` + `:130` | STDIN slurp + decode in eval | T (JSON) | §6 | n/a | 4 |
| `hooks/pretooluse-sandbox-logging:39` + `:42` | STDIN slurp + decode, inside `eval` (:38) | T (JSON) | stdin rule | n/a | 4 |
| `hooks/sessionstart-hooks-check:90` + `:91` | STDIN slurp + decode, inside `eval` (:89) | T (JSON) | stdin rule; the payload `cwd` (used as `chdir`, :97) then `encode_text` (D3) | n/a | 4 |
| `hooks/stop-stale-status-detector:39` | backtick `git diff HEAD --name-only -- '<glob>'` (shell-quoted pathspec) | B (paths) | `capture_git(…,'diff','HEAD','--name-only','-z','--','implementation-guide/*/[a-j]-*.md')` | n/a | 4 |
| `hooks/stop-uncommitted-changes-warning:23` | backtick `git status --porcelain -z …` | B (paths) | `capture_git` | n/a | 4 |
| `hooks/subagentstart-changeset-review-ledger:80` + `:83` | STDIN slurp + decode, inside `eval` (:79) | T (JSON) | stdin rule | n/a | 4 |
| `hooks/subagentstop-changeset-review-capture:186` + `:189` | STDIN slurp + decode, inside `eval` (:185) | T (JSON) | stdin rule (§6) | n/a | 4 |
| `hooks/userpromptsubmit-context-inject:39` + `:40` | STDIN slurp + decode, inside `eval` (:38) | T (JSON) | stdin rule; `cwd` → `encode_text` (D3) | n/a | 4 |
| `migrations/migrate-v2.1-to-v2.2:287` | strict decode of a phase file at HEAD (open item on failure) | T | `decode_text` in the same eval | n/a | 4 |
| `migrations/migrate-v2.1-to-v2.2:340`, `:341`, `:422` | `Encode::encode` body/header/record | T→B | `encode_text` | n/a | 4 |
| `migrations/migrate-v2.1-to-v2.2:398` | lenient decode of its own `.migrations/v2.2/<tree>.md` record | T | `decode_text` in eval (D10: decode before the first write); d- decides the failure state | n/a | 4 |
| `migrations/migrate-v2.1-to-v2.2:38` | `use Encode` | — | removed | — | 4 |

Script callers of the moved helpers (import change only): `backlog-manager:207`
(`read_free_text_file`); `cwf-apply-artefacts:535,544,620,625,729,731,892,1220,1231,1264,1268,1307,1308`;
`cwf-checkpoint-commit:58`; `cwf-claude-settings-merge:716`; `cwf-record-finding-resolution:159`;
`plan-mechanical-check:253`; `review-report-preserve:255,284,396,428,543`;
`security-review-changeset:979,1574`; `security-review-classify:250`; `template-copier-v2.1:134`;
`cwf-manage:262,670`; `migrate-v2.1-to-v2.2:394,456,525,527`; `append_diagnostic` in
`pretooluse-bash-tool-check:316`, `pretooluse-payload-capture:155,160,171`,
`pretooluse-planning-write-guard:101`, `pretooluse-sandbox-logging:65`,
`subagentstart-changeset-review-ledger:97,108,115,127,132,133`.

### 1d. `%IO_BYTES_EXEMPT` candidates

| entry | reason |
|---|---|
| `.cwf/lib/CWF/TaskStack.pm` — `sysopen(… O_RDWR \| O_CREAT \| O_NOFOLLOW \| O_NONBLOCK, 0600)` (:219) | lock: holds no text; non-blocking `flock` semantics of its own (D7) |
| `.cwf/scripts/cwf-manage` — `sysopen($fh, $path, O_RDWR \| O_CREAT \| O_NOFOLLOW, 0600)` (:369) | update lock: holds no text; `LOCK_NB` refusal path differs (D7) |
| `t/lib/CWFTest/Fixtures.pm` `run_cmd` (:160-188) child redirects | D12; per §9 the entry must also cover its 3 `tempfile` calls and its `binmode` |
| `t/cwf-manage-update.t:52,59,82` `sysopen` lock tests | §9 |
| `.cwf/lib/CWF/Validate/PerlConventions.pm:678` in-memory `open '>', \$report` | **not in the design** (N5) |
| `.cwf/lib/CWF/SecurityReview.pm:58-83` classifier pipes | **not in the design**; only if no stdin-feeding primitive is added (N1) |
| `.cwf/scripts/command-helpers/cwf-git-hook-dispatch:94-121` `run_part` | **not in the design**; same (N1) |

Added by 303.1.2 f- for 303.1.3's exemption set (each a `follow => 1`, a Latin-1
JSON round trip, or a byte-level site `CWF::IO` cannot express):

| entry | reason |
|---|---|
| `.cwf/lib/CWF/SecurityReview.pm` classifier pipes | **retired**: `classify_message` now uses `capture_cmd(stdin =>)` (A3) |
| `t/lib/CWFTest/Fixtures.pm` `read_file` — `read_bytes($path, follow => 1)` | a test reads through a fixture's symlink, as it always has |
| `.cwf/lib/CWF/Validate/Security.pm` `_sha256` — `read_bytes($file, follow => 1)` | an install lays recorded files down as symlinks (`.claude/agents`); the digest is the target's |
| `.cwf/scripts/cwf-manage` `_apply_recorded_perms` — `read_bytes($abs, follow => 1)` | the same digest, matching `Validate::Security::_sha256` |
| `.cwf/scripts/command-helpers/cwf-markdown-reader` `read_file` — `read_bytes($path, follow => 1)` | a general reader; an installed skill is often a link |
| `.cwf/scripts/command-helpers/cwf-apply-artefacts` `bytes_or_die($path, follow => 1)` (`_hooks_move`, the default-part compare) | the project's own hook may be a link; its target is what moves |
| `.cwf/scripts/command-helpers/cwf-claude-settings-merge` `read_latin1_json`, `read_settings`, the `->latin1` encoder | A8: the user's settings round-trip byte for byte |
| `.cwf/scripts/command-helpers/tool-check-seed` `atomic_write` exclusive branch (`sysopen O_EXCL`, `binmode`, `link`) | A3: must tell EEXIST (`EXIT_ALREADY`) from any other failure |
| `t/*.t` `Test::More->builder` `binmode` (4 files) | Test::More's own output handles |

### Notes raised by §1

- **N1. Two stdin-feeding children have no D1 home.** `SecurityReview::classify_message`
  (`SecurityReview.pm:58-88`) writes the message to the classifier's STDIN and reads its
  STDOUT; `cwf-git-hook-dispatch::run_part` (:92-127) writes git's hook input to each
  part's STDIN with stdout/stderr inherited. `capture_cmd` forces STDIN to `/dev/null`
  (`Common.pm:436`) and `run_quiet` silences output. D1 lists neither site.
- **N2. Primitives D1 names but does not provide.** `File::Temp` is a D1 primitive, yet the
  API has no temp-dir/temp-file call: `cwf-manage:627` (`tempdir`),
  `cwf-apply-artefacts:907-913` (two temp files), and in `t/` 147 of 164 files (§9).
  `<STDIN>` line reads for an interactive prompt (`cwf-apply-artefacts:382`) cannot use the
  slurping `read_stdin_bytes`. `tool-check-seed`'s exclusive `link()`-based write
  (:265-) has no `write_bytes` option.
- **N3. `utf8::is_utf8` is a representation test, not a conversion.** D11's "`utf8::`
  forms" would flag `Common.pm:1752` and the `is_utf8` guards at `ArtefactHelpers.pm:281`,
  `Common.pm:1016`, `ReviewCapture.pm:397`, `TaskState.pm:1509,2224,5554`,
  `alignment-resolve:372`, `cwf-checkpoint-commit:26`, `pretooluse-bash-tool-check:287`.
  Most go with the conversion; `Common.pm:1752` (a bytes-only contract check) stays, so
  the rule should match `utf8::(?:en|de)code|upgrade|downgrade` only, or exempt it.
- **N4.** `ReviewCapture.pm:377` is a third lenient verdict decode (it decides whether a
  capture may overwrite), besides D5's `SecurityReview.pm:533/:608`.
- **N5.** `PerlConventions.pm:678` opens an in-memory handle for `Pod::Checker`; `io_boundary`
  as specified would flag the guard's own module.
- **N6.** `alignment-resolve:372/406/426` substitute on purpose ("never a die", :406); D5's
  strict-for-files rule reverses that, so d- must name the failure state (a defect entry).
- **N7. Paths printed for a program.** Under D4 STDOUT carries `:encoding(UTF-8)`, so every
  existing `print "$path\n"` of a bytes path (D3) double-encodes non-ASCII unless routed
  through `print_bytes`. That is a class of sites not enumerated here (it is output, not a
  primitive); the JSON outputs that carry paths are in §2, and `ack_reason`'s `$target`
  (`subagentstop-changeset-review-capture:177-180`, emitted at :237/:243) is one.

## 2. JSON sites

D4 rule: in = `decode_text` then `JSON::PP->new->decode` (no `->utf8`); out =
`JSON::PP->new…->encode` (no `->utf8`) then `encode_text`, or `write_json`. Abbreviations:
**R** = `read_json($path)` (which does read → `decode_text` → parse); **S** = stdin rule
(`read_stdin_bytes` → `decode_text` → `JSON::PP->new->decode`); **E** = `JSON::PP->new…->encode`
then `encode_text`/`print_bytes`, or printed as characters through STDOUT's
`:encoding(UTF-8)` layer.

| file:line | current form | proposed form (D4) | digest / record / path concerns |
|---|---|---|---|
| `.cwf/lib/CWF/ActiveHours.pm:159` + `:170` | `JSON::PP->new->utf8`, `->decode($line)` per transcript line | `decode_text($line)` + `JSON::PP->new->decode`, both inside the `malformed` eval | none (counts only) |
| `.cwf/lib/CWF/ArtefactHelpers.pm:50` | `read_json_file`: `JSON::PP->new->decode($blob)` on `:raw` octets → one Latin-1 char per octet (comment :42) | **R** (`read_json`) | callers: `Versioning.pm:112` (trunk name, then `check-ref-format` and git — a non-ASCII branch name goes back out as bytes via `encode_text`); `cwf-apply-artefacts:247,254` (manifest: `sha256` values are ASCII hex — unaffected; `src`/`dest` paths become characters → `encode_text` at use, D3); `cwf-claude-settings-merge:149,769,806` (merged into settings and re-serialised; see :994) |
| `.cwf/lib/CWF/ArtefactHelpers.pm:59-60` | `atomic_write_json`: `->utf8->pretty->indent_length(2)->canonical->encode` | `write_json` | callers `PhaseBaseline.pm:185`, `PhaseSetHistory.pm:685`; output bytes identical for character input |
| `.cwf/lib/CWF/GitHooks.pm:153` | `JSON::PP->new->decode($blob)` on `read_regular` octets (Latin-1 chars) | **R** (`read_json(…, max => MANIFEST_MAX)`) | values are sha256 hex compared at `:171`/`:468` — unaffected; keys are paths (ASCII in practice) |
| `.cwf/lib/CWF/PhaseSetHistory.pm:616` | `JSON::PP->new->utf8->decode($octets)` | `decode_text` + `JSON::PP->new->decode` | the parsed approvals (task, phase_set, from_type) are compared, not digested |
| `.cwf/lib/CWF/Validate/Config.pm:67` | `decode_json($json)` | **R** | none |
| `.cwf/lib/CWF/Validate/Hooks.pm:191` | `JSON::PP->new->decode($blob)` (Latin-1 chars) | **R** | none |
| `.cwf/lib/CWF/Validate/SectionRefs.pm:334` | `JSON::PP->new->utf8(0)->decode($out)` on a `:encoding(UTF-8)` pipe | `capture_cmd` → `decode_text` → `JSON::PP->new->decode` | none |
| `.cwf/lib/CWF/Validate/Security.pm:102` | `decode_json($json)` (script-hashes) | **R** | `sha256` compared as hex; each entry's `path` is used to open/stat the file → `encode_text` at use (D3) |
| `.cwf/lib/CWF/Validate/Security.pm:439` | `decode_json($blob)` (install-manifest) | **R** | as :102 |
| `.cwf/lib/CWF/Versioning.pm:60` | `decode_json($json)` | **R** | none |
| `.cwf/lib/CWF/Versioning.pm:305-306` | `JSON::PP->new->pretty->indent_length(2)->canonical->encode` to a layer-less temp handle | `write_json(…, mode => 'preserve')` | fixes a latent wide-character write (§1b) |
| `.cwf/lib/CWF/WarningBaseline.pm:39` | `JSON::PP->new->utf8->decode($octets)` | `decode_text` + `JSON::PP->new->decode` | entries are compared against warning text, not digested |
| `.cwf/lib/CWF/WorkflowFiles.pm:858` | `decode_json($json)` in eval | **R** | none |
| `alignment-resolve:665` | `JSON::PP->new->utf8->decode($blob)` | **R** | `project-docs-path` is a path → bytes via `encode_text` (D3) |
| `best-practice-resolve:214` | `JSON::PP->new->utf8->decode($blob)` | **R** (keep the three warn-and-ignore branches) | none |
| `context-inheritance-v2.0:184-185`, `context-inheritance-v2.1:252-253` (comment :221 argues "no ->utf8 because -CDSLA") | `->pretty->indent_length(2)->canonical->encode`, printed | **E** | output carries paths (`path`, `name`) — N8 |
| `context-manager.d/hierarchy:68` (comment :67 argues the same) | as above | **E** | `full_path`, `task_slug` are on-disk names — N8 |
| `status-aggregator-v2.0:336-337`, `status-aggregator-v2.1:592-593` | as above | **E** | task names/paths — N8 |
| `template-copier-v2.1:908` (comment :906-907) | as above | **E** | `destination`, `files_created` — N8 |
| `cwf-apply-artefacts:321` | `JSON::PP->new->decode($_[0])` on a committed blob (Latin-1 chars) | `decode_text` + `JSON::PP->new->decode` in the loader | manifest (as `ArtefactHelpers.pm:50` row) |
| `cwf-claude-settings-merge:324` | `JSON::PP->new->decode($blob)` (Latin-1 chars) | **R** | settings re-serialised at :994 |
| `cwf-claude-settings-merge:994-995` | `JSON::PP->new->latin1->pretty->indent_length(2)->canonical->encode` (round-trips Latin-1 chars back to the same octets; a `\u` escape above U+00FF "stays an escape", :992-993) | `write_json` | **behaviour change**: after the switch, a `\uXXXX` escape in `.claude/settings.json` (or the manifest) is rewritten as a literal UTF-8 character on the next merge. Byte-identical for ASCII settings |
| `tool-check-seed:196` (comment :191-195 argues for `->utf8`) | `JSON::PP->new->utf8->decode($blob)` | **R** | none |
| `tool-check-seed:293` (comment :290) | `->canonical->pretty->utf8->encode` | `JSON::PP->new->canonical->pretty->encode` + `encode_text` | output bytes identical for valid text |
| `cwf-manage:389` | `JSON::PP->new->decode($blob)` (parse check only) | **R** | none |
| `cwf-manage:1520` | `JSON::PP::decode_json($json_text)` | **R** | paths → `encode_text` at use (D3) |
| `hooks/pretooluse-bash-tool-check:170` (comment :164-169 argues for `->utf8`) | `JSON::PP->new->utf8->decode($blob)` | **R** | none |
| `hooks/pretooluse-bash-tool-check:314-316` | `JSON::PP->new->canonical->encode` → `append_diagnostic` | **E** → `append_text` (encodes) | none |
| `hooks/pretooluse-bash-tool-check:327` | `JSON::PP->new->canonical->encode` printed (deny) | **E** | reason text only |
| `hooks/pretooluse-bash-tool-check:403` | `JSON::PP->new->decode($raw)` | **S** | `command_hash` (:287) over the decoded command: under PERL5OPT today the hook may see Latin-1 chars or decoded chars depending on locale; after, always UTF-8 bytes. The hash is transient state (`last_denied` in `$TMPDIR`), so at most one repeat-deny suppression is lost once |
| `hooks/pretooluse-bash-tool-check:786` | `JSON::PP->new->decode($blob)` | **R** | none |
| `hooks/pretooluse-changeset-review-capture:77` | `JSON::PP->new->decode($raw)` | **S** | the captured message becomes the report bytes and the sha256 in the provenance record (`Common.pm:1755`); identical bytes for valid UTF-8 |
| `hooks/pretooluse-payload-capture:109` | `JSON::PP->new->decode($blob)` | **R** | none |
| `hooks/pretooluse-payload-capture:118` | `JSON::PP->new->decode($raw)` | **S** | none |
| `hooks/pretooluse-payload-capture:150,155,170,171` | `JSON::PP->new->canonical->encode` → `append_diagnostic` | **E** → `append_text` | none |
| `hooks/pretooluse-planning-write-guard:50` | deny JSON printed | **E** | fixed tokens only |
| `hooks/pretooluse-planning-write-guard:74` | `JSON::PP->new->decode($blob)` (knob) | **R** — §6 | none |
| `hooks/pretooluse-planning-write-guard:91` | observe record encode | **E** → `append_text` | none |
| `hooks/pretooluse-planning-write-guard:130` | `JSON::PP->new->decode($raw)` | **S** — §6 | `file_path` → `encode_text` (D3) |
| `hooks/pretooluse-sandbox-logging:42`, `:54` | decode payload; encode record | **S**; **E** → `append_text` | none |
| `hooks/sessionstart-hooks-check:91`, `:115` | decode payload; encode `systemMessage` printed | **S**; **E** | `cwd` → `encode_text` |
| `hooks/subagentstart-changeset-review-ledger:83` | `JSON::PP->new->decode($raw)` | **S** | ledger lines appended via `append_diagnostic` |
| `hooks/subagentstop-changeset-review-capture:189` | `JSON::PP->new->decode($raw)` | **S** | as pretooluse-changeset-review-capture:77 |
| `hooks/subagentstop-changeset-review-capture:237` | block decision encode, printed :243 | **E** | `ack_reason` interpolates `$target`, a bytes path (N7) |
| `hooks/userpromptsubmit-context-inject:40` | `JSON::PP->new->decode($raw)` | **S** | `cwd` → `encode_text` |
| `cwf-markdown-reader:335-349`, `:578` | hand-rolled JSON (`json_string`) for `sections --json`, `file` = the path operand | **E** or `json_string` over `decode_text`-ed text | the path is bytes (D3) — N8 |

**Digests and sealed records.** No sealed record or `record_digest` is computed over a
JSON-decoded value. The digests that could move are the five `utf8::encode if is_utf8`
sites (`ArtefactHelpers.pm:281` `record_digest`, `TaskState.pm:1509` `finding_key`,
`:2224` → `:2340` `review_record_masked`, `:5554` `_marker_digest`,
`pretooluse-bash-tool-check:287`) plus `Backlog.pm:854` (`mint_uid`). Each is
digest-identical after the change **provided its input is characters**: today they digest
the UTF-8 bytes of decoded input, or the raw bytes of undecoded input — the same octets for
valid UTF-8. Replacing `utf8::encode if is_utf8` with an unconditional `encode_text` would
double-encode any caller that still passes bytes, so the conversion order matters: callers
of these five (lines from `_read_lines`/`read_text`) must be on `read_text` first. AC8
(recorded digests verify) is the test.

- **N8. JSON output that carries paths.** `context-inheritance-v2.0/2.1`,
  `context-manager.d/hierarchy`, `status-aggregator-v2.0/2.1`, `template-copier-v2.1`, and
  `cwf-markdown-reader sections --json` serialise on-disk names. Under D3 those are bytes;
  JSON holds characters. Each needs a rule: `decode_text` the path for the JSON (a
  non-UTF-8 name then fails), or `display` it. D3 covers "printed for a program" with
  `print_bytes`, which does not apply inside a JSON string.

## 3. `system`/`exec` sites in `.cwf/lib` and `.cwf/scripts`

`no_shell_spawn` (D11) passes the block form and a first argument that is a
non-interpolating one-word literal `[\w./+-]+`.

| file:line | form | passes as designed? | if not: conversion |
|---|---|---|---|
| `.cwf/lib/CWF/Common.pm:296` | `exec(@cmd)` (`run_quiet`) | no (array) | moves into `CWF::IO`, becomes `exec { $cmd[0] } @cmd` (D1). Callers all pass ≥2 elements today: `Common.pm:1969`, `TaskPath.pm:1500,1502`, `task-workflow.d/delete:163,315,412,426,438` |
| `.cwf/lib/CWF/Common.pm:455` | `exec { $program } $program, @args` | yes (block) | moves |
| `.cwf/lib/CWF/SecurityReview.pm:71` | `exec { $CLASSIFIER } $CLASSIFIER` | yes (block) | — (N1 for the pipe) |
| `.cwf/lib/CWF/Validate/Consistency.pm:171` | `exec('git', '-C', …)` | yes | becomes `capture_git` (D1) |
| `.cwf/lib/CWF/VersionRouter.pm:74` | `exec($script_path, @args)` | **no** (variable) | **live shell path**: callers pass `@ARGV` (`VersionRouter.pm:96`, `context-manager.d/inheritance:25`, `workflow-manager.d/status:27`); with no arguments it is a one-string `exec` of `"$script_dir/<name>-<ver>"`, word-split or shell-run if the checkout path has a space or metacharacter. Block form `exec { $script_path } $script_path, @args` |
| `.cwf/lib/CWF/Versioning.pm:365` | `system('git', 'tag', '-a', …)` | yes | — |
| `checkpoints-branch-manager:49`, `:59`, `:83` | `system("git", …)` | yes (double-quoted, no `$`/`@`) | — |
| `context-manager:18` | `exec $commands{$subcommand}, @ARGV` | **no** | **live shell path** — same shape as `create:20`: `@ARGV` is empty after the `shift` (:7) for `context-manager location`, so the one-string path `"$script_dir/context-manager.d/location"` goes to the shell. Block form |
| `task-workflow:17` | `exec $commands{$subcommand}, @ARGV` | **no** | **live shell path** (e.g. `task-workflow next-num` with no args). Block form |
| `workflow-manager:17` | `exec $commands{$subcommand}, @ARGV` | **no** | **live shell path**. Block form |
| `task-workflow.d/create:20` | `exec("$parent_dir/template-copier-v2.1", @ARGV)` | **no** (interpolating literal) | **live shell path** (named in D11). Block form |
| `cwf-apply-artefacts:407` | `system('git', 'diff', '--no-index', …)` | yes | — |
| `cwf-checkpoint-commit:134`, `:162`, `:177` | `system('git', …)` | yes | — |
| `cwf-checkpoint-commit:188` | `system("$FindBin::Bin/../cwf-manage", 'validate')` | **no** (interpolating literal) | not live (two arguments → no shell). Block form, or `run_quiet` does not fit (output is shown) — block form |
| `cwf-detect-merges:47` | `exec('git', @args)` | yes | becomes `Common::capture_git` (D1) |
| `cwf-git-hook-dispatch:108` | `exec { $path } $path, @args` | yes (block) | — (N1 for the stdin pipe) |
| `security-review-changeset:2321` | `exec('git', @NO_HOOKS, @args)` | yes | becomes `run_quiet` (D1) |
| `status-aggregator-v2.0:135`, `status-aggregator-v2.1:246` | `exec('git', @args)` | yes | become `capture_git` (D1) |
| `cwf-manage:440` | `system($helper, $git_root, $clone_dir, @$extra)` | **no** (variable) | not live (≥2 args). Block form `system { $helper } $helper, …` (exit status decoded by `child_status`, so `run_quiet` would silence output the update shows) |
| `cwf-manage:450` | `system($helper)` | **no** | **live shell path** (named in D11). Block form `system { $helper } $helper` |
| `cwf-manage:467` | `system($helper, $git_root)` | **no** (variable) | not live. Block form |
| `cwf-manage:630`, `:638` | `system("git", …)` | yes | — |
| `cwf-manage:711` | `system('bash', $installer)` | yes | — |

Live shell paths: **6**, not 2 — D11's two (`cwf-manage:450`, `task-workflow.d/create:20`)
plus the three dispatchers (`context-manager:18`, `task-workflow:17`, `workflow-manager:17`)
and `VersionRouter.pm:74`. The dispatchers' `exec LIST` with an empty `@ARGV` is a
one-element list, which Perl hands to `/bin/sh -c` when it contains a metacharacter and
otherwise word-splits — both wrong for a checkout path containing a space.

Pipe-opens in list form with a variable program (`Common.pm:1885` `$MARKDOWN_READER, @argv`;
`Validate/SectionRefs.pm:309` `$reader, 'sections', …`) are safe today because their
argument lists are literal and non-empty; both become `capture_cmd` (§1).

## 4. `capture_cmd` / `capture_git` / `pinned_git` callers in scalar context (D6)

98 matching lines in `.cwf/lib` and `.cwf/scripts` (scratch scan of each full statement),
including 22 in `security-review-changeset` (its local wrapper and its callers), the
`$git` closure in `migrate-v2.1-to-v2.2`, and one regex (`Validate/PerlConventions.pm:821`).
Every call not in the table below is a list assignment and is unaffected:

| file:line | context | relies on `''` on spawn failure? |
|---|---|---|
| `.cwf/lib/CWF/Common.pm:344` | `return capture_cmd($opt, 'git', @args)` in `capture_git` | propagates the caller's context — no own reliance |
| `.cwf/lib/CWF/Common.pm:593` | `return capture_git(…)` in `pinned_git` | propagates |
| `plan-mechanical-check:237` | `my $out = capture_git({stderr=>'discard'}, 'hash-object', '--', $plan_file)` | **yes**: on `''` the regex at :242 fails, `$rev` stays undef and the run continues without a reviewed-bytes identity. After D6 a spawn failure dies the helper instead. d- decides whether that is the wanted outcome (it is the fail-loud direction) |
| `security-review-changeset:382,395,560,652,666,669,777,779,968,1202,1689,1714,1727,1730,2420,2434` | scalar/void calls to the **local** `capture_git` (:1124-1134), which calls `CWF::Common::capture_git` in list context and exits 1 on any non-zero code | no — unaffected |
| `migrate-v2.1-to-v2.2:95` | `my $git = sub { pinned_git($top, @_) }`; every use (`:96`, `:209`, `:216`) is list | no |

D6's "list-context `-1` handlers" citations: `Common.pm:472` is `git_failed` (list values, fine);
`Common.pm:1970` is `run_quiet`'s `-1`, and `cwf-manage:428` is `child_status` decoding
`system()`'s `-1` — neither is a `capture_cmd` handler. The only `capture_cmd` `-1` handler
outside `Common.pm` is `TaskState.pm:3035` (list context, `:3031`).

In `t/` (outside this section's scope, listed for d-): scalar `capture_git` at
`t/common.t:574` (and a subtest named "scalar context returns stdout", `:570`),
`t/plan-mechanical-check.t:519`, `t/review-report-preserve.t:664,1223,1247,1518`; none
exercises a spawn failure. `t/validate-perl-conventions.t:774,810,830,832` are scalar calls
inside fixture source.

## 5. `Common::printable` callers

Definition: `.cwf/lib/CWF/Common.pm:573`. Excluded: import lines, and `backlog-manager:846` (the words "printable ASCII" in a message, not a call). 47 call lines (48 calls; `Common.pm:1664` has two).

Rule (D2): a value quoted inside a refusal, error or warning keeps `printable`; content in normal output moves to `display`.

| file:line | Context | Decision |
|---|---|---|
| `.cwf/lib/CWF/Backlog.pm:521` | `_first_line_diff`: quoted line in a round-trip failure die (`:580`) | keep |
| `.cwf/lib/CWF/Common.pm:1657` | `read_free_text_file` die: scratch level not owned | keep |
| `.cwf/lib/CWF/Common.pm:1662` | die: no such file | keep |
| `.cwf/lib/CWF/Common.pm:1664` (×2) | die: not under scratch dir (path, parent) | keep |
| `.cwf/lib/CWF/Common.pm:1672` | die: not directly in task-<num> | keep |
| `.cwf/lib/CWF/Common.pm:1673` | same die, parent | keep |
| `.cwf/lib/CWF/Common.pm:1677` | die: too large | keep |
| `.cwf/lib/CWF/Common.pm:1679` | die: read failure `$why` | keep |
| `.cwf/lib/CWF/Common.pm:1680` | die: not owned by you | keep |
| `.cwf/lib/CWF/Common.pm:1684` | die: not valid UTF-8 | keep |
| `.cwf/lib/CWF/Common.pm:1692` | die: empty | keep |
| `.cwf/lib/CWF/PhaseSetHistory.pm:776` | validation violation `actual => 'git-failed: …'` (git detail) | keep (violation report) |
| `.cwf/lib/CWF/TaskState.pm:3376` | refusal: `'<step>' is not a reviewed step` | keep |
| `.cwf/lib/CWF/TaskState.pm:3417` | `_round_limit_problem`: refusal detail, config key/file | keep |
| `.cwf/lib/CWF/Versioning.pm:113` | `trunk_ref` die: config read error text | keep |
| `.cwf/lib/CWF/Versioning.pm:114` | die: path not a JSON object | keep |
| `.cwf/lib/CWF/Versioning.pm:118` | die: cannot read trunk name | keep |
| `.cwf/lib/CWF/Versioning.pm:119` | `$shown`, used only in the die at `:122` | keep |
| `.cwf/scripts/command-helpers/backlog-manager:168` | `die_user` unknown argument | keep |
| `backlog-manager:503` | `die_user` invalid --task-type | keep |
| `backlog-manager:509` | `die_user` invalid --priority | keep |
| `backlog-manager:537` | `die_user` title already used | keep |
| `backlog-manager:621` | `die_user` --title would be stored as | keep |
| `backlog-manager:628` | `die_user` metadata would be stored as | keep |
| `backlog-manager:702` | `$what` slug, used in `die_user` at `:695`/`:719`/`:723` | keep |
| `backlog-manager:706` | `$what` title, same dies | keep |
| `backlog-manager:713` | candidate list inside the ambiguity `die_user` (`:719`); comment `:709–710` says the line is meant to be pasted | keep |
| `backlog-manager:878` | `info` (STDERR `[CWF] INFO`, `:63`): "not found in BACKLOG (already retired?)", quoted slug | borderline: informational, but quoted; keep (`'` escape load-bearing) |
| `backlog-manager:879` | same `info`, quoted title | borderline: keep |
| `backlog-manager:897` | `info`: "'<title>' already present … skipping CHANGELOG write" | borderline: keep (quoted) |
| `backlog-manager:956` | `die_user` more than one entry without UID | keep |
| `backlog-manager:962` | `die_user` block already under Task | keep |
| `backlog-manager:979` | `die_user` block already under Task | keep |
| `backlog-manager:1171` | `die_user` title collision | keep |
| `backlog-manager:1267` | `normalise --dry-run` report: one line per changed entry, `'%s' line %d: expected …` (`:1263–1268`) | **normal output → `display` candidate**; but single-quoted, so `'` escape matters; d- decides |
| `backlog-manager:1365` | `warn` could not remove | keep |
| `.cwf/scripts/command-helpers/checkpoints-branch-manager:104` | `$fail` symlinked task dir | keep |
| `checkpoints-branch-manager:110` | `warn` review run unreadable (dir) | keep |
| `checkpoints-branch-manager:111` | same warn, wf basename | keep |
| `checkpoints-branch-manager:115` | `$fail` cannot read task state | keep |
| `checkpoints-branch-manager:122` | `warn` ignored path | keep |
| `checkpoints-branch-manager:125` | refusal: not committed path | keep |
| `checkpoints-branch-manager:213` | `warn` keepalive refs not swept (ref list) | keep (warning) |
| `.cwf/scripts/command-helpers/cwf-checkpoint-commit:183` | `warn` could not remove msg file | keep |
| `.cwf/scripts/command-helpers/task-workflow.d/delete:232` | `$cannot` cannot resolve common dir | keep |
| `task-workflow.d/delete:269` | `$cannot` git does not see task tree | keep |
| `.cwf/scripts/command-helpers/template-copier-v2.1:987` | `warn_msg` could not remove | keep |

Counts: 48 calls on 47 lines, in 10 files (5 lib, 5 scripts). 44 keep unambiguously; 3 borderline INFO lines (`backlog-manager:878`, `:879`, `:897`), keep recommended; 1 normal-output candidate for `display` (`backlog-manager:1267`). No current `printable` caller prints a listing, commit subject or path list on normal output other than `:1267`; the D2 `display` sites are mostly new (D10 path lists) or sites that today print raw.

## 6. Gating hooks (D14)

A hook that emits a deny or block decision. Three do, not one:

| hook | decision emitted | input transforms (today) | existing local handling each new transform must sit inside | outcome for malformed input today (kept) |
|---|---|---|---|---|
| `pretooluse-planning-write-guard` | `permissionDecision: deny` (`emit_deny` :48-58, called :190) | STDIN slurp :129 (outside any eval); `JSON::PP->new->decode` :130 inside `eval { }`; `file_path` extracted :143-146 (characters, no encode); config `read_knob` :65-82 (`-e` :69, `-f && !-l` :70, open :71, decode :74 in eval); roots `derive_roots` :109-117 (`find_git_root` backticks `Common.pm:102/108` + backtick :113); task context `infer_contained` :122-126 (`eval`, warnings muted) → TCI (`TaskContextInference.pm:310`, `:337` backticks, `:581` `read_regular`) | (1) `read_stdin_bytes` + `decode_text` + parse all inside the :130 eval, so a decode failure leaves `$data` undef; (2) `encode_text($fp)` inside an eval at :144-145 whose failure leaves `$file_path` undef (→ `target:unresolved`, :163-165); (3) `read_json` in `read_knob`: `absent` → `off`, every other `$why` (symlink, not-regular, unreadable, invalid-utf8, invalid-json, oversize) → `enforce`; (4) TCI's converted reads/`capture_git` die inside `infer_contained`'s eval → `confidence` `error` → deny via `decide` | undecodable payload → no `file_path` → knob read → deny (`enforce`/invalid knob), log (`observe`), pass (`off`). Changes per D14: a non-UTF-8 config now reads `enforce` (today: Latin-1 parse, may read `off`) |
| `pretooluse-bash-tool-check` | `permissionDecision: deny` (`emit_deny` :325-334) | `run_hook` :401-: STDIN :402 + decode :403; layer files `read_layer_file` :157-173 (`absent`/`unreadable`/`unparseable`); `read_last_denied` :253-262; `command_hash` :284-289; observe log :313-320 | everything inside `run_hook`, which the entry wraps in `eval { run_hook(); 1 }` (:807); `read_layer_file`'s three states map from `read_json`'s `$why` (§1c) | **fail-open by design** (:806 comment): any exception → empty stdout, exit 0 (allow). D14 keeps it |
| `subagentstop-changeset-review-capture` | `decision: block` (:237-240, printed :243) — blocks a subagent's stop and makes it re-emit | STDIN :186 + decode :189 (inside `eval` :185-241); `capture_report` (`ReviewCapture.pm`: `read_regular` :236, lenient decode :377, `utf8::encode` :397, write :424); `classify_message` (`SecurityReview.pm:58-88`, encoding pipes) | the :185 eval: a die anywhere leaves `$decision` undef → the stop is allowed. `ReviewCapture.pm:377` strict decode (N4) sits in `capture_report`'s classify branch | undecodable payload → no capture, no block (allow). Same after |

Not gating (they never print a decision): `pretooluse-changeset-review-capture` (writes
nothing JSON-shaped to stdout on purpose, comment :50), `pretooluse-payload-capture`,
`pretooluse-sandbox-logging`, `sessionstart-hooks-check` (a `systemMessage` only),
`stop-stale-status-detector`, `stop-uncommitted-changes-warning`,
`subagentstart-changeset-review-ledger`, `userpromptsubmit-context-inject`. Each wraps its
body in an `eval` (lines in §1c), which is where its stdin conversion goes.

D14 says "d- lists them (today `pretooluse-planning-write-guard`)". The definition it gives
("emits a deny/block decision") also covers `pretooluse-bash-tool-check` (which D14 names
separately as fail-open) and `subagentstop-changeset-review-capture`, which D14 does not
mention.

## 7. Scripts needing `init_script()`

All files under `.cwf/scripts` with a perl shebang (`.sh` excluded): **61**. All 61 are recorded in `.cwf/security/script-hashes.json`.

| # | Script | `check_perl5opt()` call | binmode STD handles | `@ARGV` decode | Hashed |
|---|---|---|---|---|---|
| 1 | `.cwf/scripts/command-helpers/alignment-resolve` | 94 | - | - | y |
| 2 | `.cwf/scripts/command-helpers/backlog-manager` | - | - | - | y |
| 3 | `.cwf/scripts/command-helpers/best-practice-resolve` | 60 | - | - | y |
| 4 | `.cwf/scripts/command-helpers/checkpoints-branch-manager` | - | - | - | y |
| 5 | `.cwf/scripts/command-helpers/context-inheritance-v2.0` | - | - | - | y |
| 6 | `.cwf/scripts/command-helpers/context-inheritance-v2.1` | - | - | - | y |
| 7 | `.cwf/scripts/command-helpers/context-manager` | - | - | - | y |
| 8 | `.cwf/scripts/command-helpers/context-manager.d/hierarchy` | 30 | - | - | y |
| 9 | `.cwf/scripts/command-helpers/context-manager.d/inheritance` | 21 | - | - | y |
| 10 | `.cwf/scripts/command-helpers/context-manager.d/location` | 10 | - | - | y |
| 11 | `.cwf/scripts/command-helpers/context-manager.d/version` | 25 | - | - | y |
| 12 | `.cwf/scripts/command-helpers/cwf-active-hours` | - | - | - | y |
| 13 | `.cwf/scripts/command-helpers/cwf-apply-artefacts` | - | - | - | y |
| 14 | `.cwf/scripts/command-helpers/cwf-check-tree-symlinks` | - | - | 103 (`Encode::decode('UTF-8', …)` over `main(@ARGV)` roots, lax; these are paths) | y |
| 15 | `.cwf/scripts/command-helpers/cwf-checkpoint-commit` | - | - | 26 (`utf8::decode` of each not-yet-decoded element, lax) | y |
| 16 | `.cwf/scripts/command-helpers/cwf-claude-settings-merge` | - | - | - | y |
| 17 | `.cwf/scripts/command-helpers/cwf-detect-merges` | - | - | - | y |
| 18 | `.cwf/scripts/command-helpers/cwf-git-hook-dispatch` | - | 60 (STDIN `:raw`) | - | y |
| 19 | `.cwf/scripts/command-helpers/cwf-mark-off-record-evidence` | - | - | - | y |
| 20 | `.cwf/scripts/command-helpers/cwf-markdown-reader` | - | 83–85 via `ensure_utf8` (`:111–115`, STDIN/STDOUT/STDERR `:encoding(UTF-8)` unless a utf8 layer is present) | 94–101 (strict `decode`, gated on UTF-8 locale and no `-CA`, `:88`; decodes every element, path operands included) | y |
| 21 | `.cwf/scripts/command-helpers/cwf-record-code-review-disposition` | - | - | - | y |
| 22 | `.cwf/scripts/command-helpers/cwf-record-finding-resolution` | - | 43 (STDERR `:raw`), 62 (STDOUT `:raw`) | - | y |
| 23 | `.cwf/scripts/command-helpers/cwf-record-reviewers` | - | 32 (STDERR `:raw`) | - | y |
| 24 | `.cwf/scripts/command-helpers/cwf-set-status` | - | - | - | y |
| 25 | `.cwf/scripts/command-helpers/cwf-version-bump` | - | - | - | y |
| 26 | `.cwf/scripts/command-helpers/cwf-version-next` | - | - | - | y |
| 27 | `.cwf/scripts/command-helpers/cwf-version-tag` | - | - | - | y |
| 28 | `.cwf/scripts/command-helpers/plan-mechanical-check` | 66 | - | - | y |
| 29 | `.cwf/scripts/command-helpers/plan-round-resolve` | 274 | - | - | y |
| 30 | `.cwf/scripts/command-helpers/review-report-preserve` | 67 | - | - | y |
| 31 | `.cwf/scripts/command-helpers/security-review-changeset` | 169 | - | - | y |
| 32 | `.cwf/scripts/command-helpers/security-review-classify` | - | - | - | y |
| 33 | `.cwf/scripts/command-helpers/status-aggregator-v2.0` | - | - | - | y |
| 34 | `.cwf/scripts/command-helpers/status-aggregator-v2.1` | - | - | - | y |
| 35 | `.cwf/scripts/command-helpers/task-context-inference` | - | - | - | y |
| 36 | `.cwf/scripts/command-helpers/task-stack` | - | - | - | y |
| 37 | `.cwf/scripts/command-helpers/task-workflow` | - | - | - | y |
| 38 | `.cwf/scripts/command-helpers/task-workflow.d/create` | 15 | - | - | y |
| 39 | `.cwf/scripts/command-helpers/task-workflow.d/delete` | 41 | - | - | y |
| 40 | `.cwf/scripts/command-helpers/task-workflow.d/next-num` | 28 | - | - | y |
| 41 | `.cwf/scripts/command-helpers/template-copier-v2.1` | 950 | - | - | y |
| 42 | `.cwf/scripts/command-helpers/tool-check-seed` | - | 636 (STDOUT `:utf8`), 637 (STDERR `:utf8`) | - | y |
| 43 | `.cwf/scripts/command-helpers/workflow-manager` | - | - | - | y |
| 44 | `.cwf/scripts/command-helpers/workflow-manager.d/control` | 32 | - | - | y |
| 45 | `.cwf/scripts/command-helpers/workflow-manager.d/gate` | 31 | - | - | y |
| 46 | `.cwf/scripts/command-helpers/workflow-manager.d/status` | 21 | - | - | y |
| 47 | `.cwf/scripts/cwf-manage` | - | - | - | y |
| 48 | `.cwf/scripts/hooks/pretooluse-bash-tool-check` | - | 537 (STDOUT `:utf8`, `--check` human output) | - | y |
| 49 | `.cwf/scripts/hooks/pretooluse-changeset-review-capture` | - | - | - | y |
| 50 | `.cwf/scripts/hooks/pretooluse-payload-capture` | - | - | - | y |
| 51 | `.cwf/scripts/hooks/pretooluse-planning-write-guard` | - | - | - | y |
| 52 | `.cwf/scripts/hooks/pretooluse-sandbox-logging` | - | - | - | y |
| 53 | `.cwf/scripts/hooks/sessionstart-hooks-check` | - | - | - | y |
| 54 | `.cwf/scripts/hooks/stop-stale-status-detector` | - | - | - | y |
| 55 | `.cwf/scripts/hooks/stop-uncommitted-changes-warning` | - | - | - | y |
| 56 | `.cwf/scripts/hooks/subagentstart-changeset-review-ledger` | - | - | - | y |
| 57 | `.cwf/scripts/hooks/subagentstop-changeset-review-capture` | - | - | - | y |
| 58 | `.cwf/scripts/hooks/userpromptsubmit-context-inject` | - | - | - | y |
| 59 | `.cwf/scripts/migrations/migrate-v2.1-file-order` | - | - | - | y |
| 60 | `.cwf/scripts/migrations/migrate-v2.1-to-v2.2` | - | - | - | y |
| 61 | `.cwf/scripts/migrations/record-phase-sets` | - | - | - | y |

Totals: 61 scripts; 17 call `check_perl5opt()` (matches D13's 17; other mentions are the definition `Common.pm:46`, its POD synopsis `Common.pm:1989`, and comments `Common.pm:786`, `template-copier-v2.1:835`); 6 binmode STD handles (`cwf-git-hook-dispatch`, `cwf-markdown-reader`, `cwf-record-finding-resolution`, `cwf-record-reviewers`, `tool-check-seed`, `pretooluse-bash-tool-check`); 3 decode `@ARGV` (`cwf-check-tree-symlinks`, `cwf-checkpoint-commit`, `cwf-markdown-reader`). `context-manager`, `task-workflow` and `workflow-manager` are dispatchers that `exec` their `.d/` subcommands; each still needs `init_script()` for its own output.

Notes against the design:
- `cwf-markdown-reader:94–101` and `cwf-check-tree-symlinks:103` decode path operands (`@ARGV` file paths / roots) to characters, which D3 forbids; both need the D3 split (paths stay bytes, only text options such as a section title decode).
- `cwf-markdown-reader:97` echoes the raw undecodable `$arg` to STDERR without `printable`/`display`.
- `cwf-record-finding-resolution:43/62` and `cwf-record-reviewers:32` set STDERR/STDOUT to `:raw` inside `usage`/`--help`, just before `pod2usage`. The comment at `cwf-record-reviewers:29–30` says why: "Pod::Text writes the `=encoding utf8` page already encoded and PERL5OPT's -CS would encode it twice". That contradicts D4's "`pod2usage` needs nothing" unless the podlators in use checks the handle's layers (section 8 settles it); if it does, these binmodes become dead and go, otherwise D4's `raw_handle` fallback is needed.

## 8. Pod::Text check (D4)

| Item | Finding |
|---|---|
| System perl | 5.038002 (`/usr/share/perl/5.38`) |
| Pod::Text version | 5.01 (`perl -MPod::Text -e 'print $Pod::Text::VERSION'`) |
| Layer check | Yes. `Pod/Text.pm:361-371` (`start_document`): sets `ENCODE = 1`, then `PerlIO::get_layers($$self{output_fh}, output => 1, details => 1)`; if the top layer has `PerlIO::F_UTF8`, `ENCODE = 0`. `Pod/Text.pm:309-334` (`output`): encodes only when `ENCODE` is set, otherwise prints characters to the handle. POD at `:849-850` documents it. D4's `Pod/Text.pm:362` citation is accurate (the comment line; the code is 364-370) |
| Documented minimum Perl | 5.20+ (`INSTALL.md:150`, `README.md:86`). No `use 5.x` / `use v5` in `.cwf/` |
| Pod::Text bundled per Perl (`corelist -a Pod::Text`) | 5.20.0: 3.18; 5.22.0: 3.18; 5.26.0: 4.09; 5.30.0: 4.11; 5.34/5.36: 4.14; 5.38.0: 5.01 |
| Consequence | The layer-check code D4 cites exists only from podlators 5.x (Perl 5.38+). On 5.20–5.36 (Pod::Text 3.18–4.14) the encoding path differs: from memory (not verified on this machine; no older perl installed), 3.x/4.x encode only when the `utf8` option is set, and otherwise print characters as is, which an `:encoding(UTF-8)` handle would encode correctly. D4's "d- verifies on the oldest supported Perl" stands as a required step: needs a 5.20 (Pod::Text 3.18) run of `--help` with non-ASCII POD |

## 9. t/ inventory

Method: a scratch Perl scan over `git ls-files t` (Perl files by extension or shebang),
skipping POD, `#`-comment lines and anything after `__END__`/`__DATA__`. Counts are lines,
not statements. Literal-mode `open` calls were classified by their mode string; seven
`open`-word false positives (test names, `@opens`, fixture strings) were dropped by hand.

### 9a. Local file helpers in `.t` files (to replace with `CWFTest::Fixtures` imports)

**97 generic helpers in 72 `.t` files** (write_file/read_file/slurp*/spew*/write_raw/
write_text/writef/_write/put/write_md/write_tmp/write_wf/write_fixture/write_stub/
overwrite_file whose body opens a file), plus **26 domain helpers** that open a file
inside a larger job. Strictly `write_file` + `slurp` by name: 51. D12's "~57" sits between
the strict and the broad count; d- should use 97 (+26) as the work list.

Replacement column: `write_file`/`read_file` are Fixtures' byte helpers (D12: thin calls
to `write_bytes`/`read_bytes`). Fixtures does not export a text pair today; the
`<:encoding(UTF-8)` slurps (24) and `>:encoding(UTF-8)` writers (14) need either a
Fixtures `read_text`/`write_text` re-export of `CWF::IO`, or `decode_text`/`encode_text`
around the byte pair. `write_tmp` (3, `t/backlog-tree-*.t`) builds on `tempfile`, so it
also leaves a `File::Temp` call behind unless Fixtures gains a temp-file helper.

Generic helpers:

| file:line | sub | what it does (layer) | Fixtures replacement |
|---|---|---|---|
| t/agent-scope-lint.t:1153 | `$slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/alignment-resolve.t:88 | `write_text` | >:raw, encodes | write_text |
| t/alignment-resolve.t:96 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/artefacthelpers.t:414 | `$slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/backlog-bootstrap-changelog.t:61 | `write_file` | >:raw, encodes | write_text |
| t/backlog-bootstrap-changelog.t:69 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/backlog-manager-argv-utf8.t:74 | `slurp_raw` | <:raw | read_file (bytes) |
| t/backlog-manager.t:77 | `_slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/backlog-roundtrip-live.t:23 | `slurp` | <:raw | read_file (bytes) |
| t/backlog-structure.t:33 | `slurp` | <:raw | read_file (bytes) |
| t/backlog-structure.t:40 | `spew` | >:raw | write_file (bytes) |
| t/backlog-tree-mutators.t:25 | `write_tmp` | tempfile+binmode :raw | write_file (bytes) |
| t/backlog-tree-parse.t:22 | `write_tmp` | tempfile+binmode :raw | write_file (bytes) |
| t/backlog-tree-validate.t:21 | `write_tmp` | tempfile+binmode :raw | write_file (bytes) |
| t/best-practice-resolve.t:91 | `write_raw` | >:raw | write_file (bytes) |
| t/best-practice-resolve.t:129 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/checkpoint-anchor.t:49 | `write_file` | >:encoding(UTF-8) | write_text |
| t/checkpoint-anchor.t:57 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/checkpoint-commit-staging.t:44 | `write_file` | >:raw | write_file (bytes) |
| t/closure-gate.t:57 | `write_file` | >:encoding(UTF-8) | write_text |
| t/closure-gate.t:65 | `slurp` | <:raw | read_file (bytes) |
| t/closure-gate.t:135 | `slurp_lines` | < | read_file (bytes) |
| t/common-read-free-text-file.t:36 | `put` | >:raw, encodes | write_text |
| t/common.t:340 | `_write_md` | >:encoding(UTF-8) | write_text |
| t/common.t:802 | `$write` | >:raw | write_file (bytes) |
| t/contextinheritance.t:17 | `write_md` | > | write_file (bytes) |
| t/cwf-apply-artefacts.t:27 | `write_file` | >:raw | write_file (bytes) |
| t/cwf-apply-artefacts.t:37 | `read_file` | <:raw | read_file (bytes) |
| t/cwf-check-tree-symlinks.t:23 | `write_file` | >:raw | write_file (bytes) |
| t/cwf-check-tree-symlinks.t:32 | `read_file` | <:raw | read_file (bytes) |
| t/cwf-claude-settings-merge.t:468 | `overwrite_file` | > | write_file (bytes) |
| t/cwf-detect-merges.t:56 | `write_file` | > | write_file (bytes) |
| t/cwf-manage-fix-security.t:104 | `slurp` | <:raw | read_file (bytes) |
| t/cwf-manage-section-refs-guard.t:35 | `_write` | >:encoding(UTF-8) | write_text |
| t/cwf-manage-update-end-to-end.t:77 | `write_file` | > | write_file (bytes) |
| t/cwf-manage-update-end-to-end.t:86 | `slurp` | <:raw | read_file (bytes) |
| t/cwf-manage-update-migrate.t:69 | `write_file` | > | write_file (bytes) |
| t/cwf-manage-update-migrate.t:78 | `slurp` | <:raw | read_file (bytes) |
| t/cwf-manage-update.t:28 | `write_file` | >:raw | write_file (bytes) |
| t/cwf-manage-update.t:37 | `read_file` | <:raw | read_file (bytes) |
| t/cwf-markdown-reader.t:36 | `slurp_raw` | < | read_file (bytes) |
| t/cwf-markdown-reader.t:47 | `writef` | > | write_file (bytes) |
| t/cwf-record-code-review-disposition.t:86 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/cwf-record-code-review-disposition.t:98 | `write_file` | >:encoding(UTF-8) | write_text |
| t/cwf-set-status.t:57 | `slurp` | < | read_file (bytes) |
| t/exec-changeset-reviewers.t:21 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/fence-converged-sites.t:29 | `write_raw` | >:raw, encodes | write_text |
| t/fence-convergence.t:29 | `write_wf` | >:raw, encodes | write_text |
| t/fence-convergence.t:315 | `slurp_raw` | <:raw | read_file (bytes) |
| t/gitattributes-entry.t:46 | `write_file` | >:raw, encodes | write_text |
| t/inheritance-task-id.t:56 | `slurp` | < | read_file (bytes) |
| t/install-bash-read-tree.t:65 | `write_file` | > | write_file (bytes) |
| t/install-bash-read-tree.t:74 | `slurp` | <:raw | read_file (bytes) |
| t/install-bash-reinstall.t:84 | `write_file` | > | write_file (bytes) |
| t/install-bash-reinstall.t:96 | `slurp` | <:raw | read_file (bytes) |
| t/installmanifest-integrity.t:34 | `slurp_raw` | <:raw | read_file (bytes) |
| t/markdownparser.t:27 | `write_md` | > | write_file (bytes) |
| t/phase-set-consumers.t:99 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/plan-mechanical-check.t:54 | `write_raw` | >:encoding(UTF-8) | write_text |
| t/plan-mechanical-check.t:118 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/plan-round-resolve.t:85 | `write_text` | >:raw, encodes | write_text |
| t/plan-round-resolve.t:95 | `slurp` | <:raw | read_file (bytes) |
| t/pretooluse-changeset-review-capture.t:213 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/pretooluse-changeset-review-capture.t:564 | `raw_slurp` | <:raw | read_file (bytes) |
| t/report-preserve.t:36 | `write_raw` | >:raw | write_file (bytes) |
| t/review-report-preserve.t:66 | `write_raw` | >:raw | write_file (bytes) |
| t/review-report-preserve.t:75 | `slurp_raw` | <:raw | read_file (bytes) |
| t/reviewer-report-contract.t:43 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/run-marker-contract.t:41 | `write_file` | >:encoding(UTF-8) | write_text |
| t/security-review-changeset-adapters.t:50 | `_slurp` | <:raw | read_file (bytes) |
| t/security-review-changeset.t:2526 | `put` | >:encoding(UTF-8) | write_text |
| t/security-review-classify.t:34 | `writef` | > | write_file (bytes) |
| t/skill-anchor-drift.t:31 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/status-set-one-read.t:42 | `write_wf` | >:raw, encodes | write_text |
| t/subagentstart-changeset-review-ledger.t:90 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/subagentstop-changeset-review-capture.t:208 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/subtask-gate.t:543 | `$slurp` | < | read_file (bytes) |
| t/task-reference-template-version.t:66 | `write_file` | > | write_file (bytes) |
| t/task-state.t:672 | `slurp_utf8` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/task-state.t:1113 | `spew_utf8` | >:encoding(UTF-8) | write_text |
| t/task-type-inference-rubric.t:46 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/template-copier-branch.t:48 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/template-copier-standing-requirements.t:72 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/template-copier-standing-requirements.t:80 | `spew` | >:encoding(UTF-8) | write_text |
| t/template-copier-symlink-refusal.t:77 | `slurp` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/tool-check-seed.t:134 | `slurp` | <:raw | read_file (bytes) |
| t/v22-rounds.t:178 | `slurp` | < | read_file (bytes) |
| t/validate-agents.t:20 | `write_file` | > | write_file (bytes) |
| t/validate-consistency.t:20 | `write_md` | > | write_file (bytes) |
| t/validate-hooks.t:21 | `write_file` | >:raw | write_file (bytes) |
| t/validate-perl-conventions.t:19 | `write_fixture` | >:encoding(UTF-8) | write_text |
| t/validate-section-refs.t:71 | `_write` | >:encoding(UTF-8) | write_text |
| t/validate-templates.t:17 | `write_file` | > | write_file (bytes) |
| t/validate-workflow.t:22 | `write_md` | > | write_file (bytes) |
| t/version-records-commit-sha.t:70 | `write_file` | > | write_file (bytes) |
| t/version-records-commit-sha.t:79 | `slurp` | <:raw | read_file (bytes) |
| t/versionrouter.t:20 | `write_stub` | >:encoding(UTF-8) | write_text |

Domain helpers that open a file themselves (keep the sub, swap its open):

| file:line | sub | what it does (layer) | Fixtures replacement |
|---|---|---|---|
| t/active-hours.t:55 | `write_jsonl` | >:raw, encodes | write_text |
| t/best-practice-resolve.t:82 | `write_json` | >:raw, encodes | write_text |
| t/cwf-claude-settings-merge.t:59 | `write_settings` | >:raw, encodes, JSON | write_json (or encode + write_file) |
| t/cwf-claude-settings-merge.t:67 | `read_settings` | <:raw, decodes, JSON | read_json |
| t/cwf-claude-settings-merge.t:672 | `write_config` | >:raw, encodes, JSON | write_json (or encode + write_file) |
| t/cwf-claude-settings-merge.t:1471 | `write_hook_with_matcher` | > | write_file (bytes) |
| t/cwf-manage-fix-security.t:27 | `_read_recorded_perms` | <, JSON | read_json |
| t/cwf-record-code-review-disposition.t:813 | `put_round` | >:raw | write_file (bytes) |
| t/cwf-version-bump.t:38 | `read_cfg` | <, JSON | read_json |
| t/pretooluse-bash-tool-check-compose.t:44 | `write_layer` | >:raw, encodes, JSON | write_json (or encode + write_file) |
| t/pretooluse-bash-tool-check.t:53 | `write_layer` | >:raw, encodes, JSON | write_json (or encode + write_file) |
| t/pretooluse-bash-tool-check.t:68 | `write_settings` | >:raw, encodes, JSON | write_json (or encode + write_file) |
| t/pretooluse-planning-write-guard.t:93 | `read_log` | <:raw | read_file (bytes) |
| t/pretooluse-planning-write-guard.t:239 | `$write_stack` | >:raw | write_file (bytes) |
| t/pretooluse-sandbox-logging.t:55 | `read_log` | <:raw | read_file (bytes) |
| t/security-review-changeset.t:824 | `write_script` | > | write_file (bytes) |
| t/security-review-changeset.t:3986 | `put_round` | >:raw | write_file (bytes) |
| t/statusaggregator.t:18 | `make_workflow_file` | > | write_file (bytes) |
| t/subagentstart-changeset-review-ledger.t:262 | `$read_matcher` | <:encoding(UTF-8) | read_text (Fixtures to export) |
| t/task-state.t:658 | `disposition_file` | >:encoding(UTF-8) | write_text |
| t/taskcontextinference.t:38 | `_write_status` | > | write_file (bytes) |
| t/tool-check-registration.t:30 | `write_plugin` | >:raw | write_file (bytes) |
| t/tool-check-registration.t:44 | `write_hook` | >:raw | write_file (bytes) |
| t/tool-check-seed.t:139 | `read_json` | <:raw via `slurp`, `->utf8->decode` | read_json |
| t/tool-check-seed.t:141 | `write_json` | >:raw, encodes, JSON | write_json (or encode + write_file) |
| t/versioning.t:159 | `read_raw_config` | <, JSON | read_json |

### 9b. Primitive sites in t/ per file

Per-file `open` count by mode (`>:raw` includes `>>:raw`; `>:enc` includes
`>>:encoding`; `<:raw` includes one `<:raw:encoding(UTF-8)`; `other` is 52 `'>&'` and 2
`'<&'` STD dups plus `t/markdownparser.t:227` (`open my $fh, ($layer // '<'), $p`)),
with the other primitive line counts beside it. **740 `open` calls in t/** (design: ~743).
Files listed: every `.t`/t/lib file with an `open`, `binmode`, backtick or Encode site.

Other primitive totals across t/ (lines):

| primitive | lines | files | note |
|---|---|---|---|
| `binmode` | 20 | 16 | 4 are `Test::More->builder` handle layers, not file I/O: `t/agent-scope-lint.t:41`, `t/cwf-record-code-review-disposition.t:30`, `t/task-state.t:22`, `t/tool-check-compose.t:18`; 3 are `:utf8` (`t/pretooluse-changeset-review-capture.t:189`, `t/subagentstop-changeset-review-capture.t:96`, `:710`) |
| backticks / `qx` / `readpipe` | 63 | 30 | in `io_boundary` scope once `t` joins `@SCAN_ROOTS` |
| `system` / `exec` | 317 | 94 | outside `no_shell_spawn` by design (D11); only a count. The per-file table below totals 297 because it lists only files that also have an `open`/`binmode`/backtick/Encode site; a plain `git grep` that also counts fixture strings gives 347 lines in 102 files |
| `Encode` / `utf8::` / JSON UTF-8 shortcuts | 131 | 51 | of which 35 lines use `decode_json`/`encode_json`/`->utf8` (below) |
| `File::Temp` (import/use lines) | 261 | 147 | 147 of 164 `.t` files; 712 `tempdir(` and 24 `tempfile(` calls |
| `sysopen` | 4 | 1 | `t/cwf-manage-update.t:52`, `:59`, `:82` (lock-site tests) |

JSON shortcut lines in t/ (would fail `io_boundary` once `t` is scanned): `t/active-hours.t:53`,
`t/artefacthelpers.t:91`, `t/best-practice-resolve.t:170`, `t/cwf-active-hours.t:73`,
`t/cwf-apply-artefacts-hooks.t:33`, `t/cwf-claude-settings-merge.t:167`,
`t/cwf-manage-fix-security.t:18`, `:32`, `:326`, `t/cwf-manage-phase-set-history.t:52`,
`t/cwf-project-template.t:29`, `t/cwf-version-bump.t:41`, `t/githooks-copies.t:157`,
`t/installmanifest-integrity.t:42`, `t/markdownparser.t:614`,
`t/pretooluse-bash-tool-check.t:57`, `:74`, `:466`, `t/security-review-changeset.t:2041`,
`t/sessionstart-hooks-check.t:54`, `t/status-aggregator-walker.t:32`, `:189`, `:216`,
`:258`, `:296`, `:326`, `:330`, `t/status-missing-phase.t:57`, `:161`, `:175`,
`t/tool-check-seed.t:140`, `:145`, `t/validate-security.t:255`, `t/validate-walker.t:38`,
`t/versioning.t:163`.

| file | < | <:raw | <:enc | > | >:raw | >:enc | >> | -\| | other | total | binmode | backtick/qx | system/exec | Encode/utf8::/JSON-utf8 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| t/active-hours.t |  |  |  |  | 1 |  |  |  |  | 1 |  |  | 3 | 1 |
| t/agent-scope-lint.t |  | 3 | 5 |  |  |  |  |  |  | 8 | 1 |  |  |  |
| t/alignment-resolve.t |  |  | 1 | 2 | 1 |  |  |  |  | 4 |  | 3 | 2 | 2 |
| t/artefacthelpers.t |  | 2 | 1 | 6 | 8 | 1 |  |  |  | 18 |  |  |  | 3 |
| t/backlog-bootstrap-changelog.t | 1 |  | 1 | 1 | 1 |  |  |  |  | 4 |  | 1 | 1 | 2 |
| t/backlog-manager-argv-utf8.t |  | 2 |  | 2 | 1 |  |  |  |  | 5 |  |  | 2 | 1 |
| t/backlog-manager.t | 1 |  | 1 | 1 | 4 |  |  |  |  | 7 |  | 2 | 2 | 4 |
| t/backlog-roundtrip-live.t |  | 1 |  |  |  |  |  |  |  | 1 |  |  |  | 3 |
| t/backlog-structure.t |  | 1 |  |  | 1 |  |  |  |  | 2 |  |  |  |  |
| t/backlog-tree-mutators.t |  |  |  |  |  |  |  |  |  | 0 | 1 |  |  |  |
| t/backlog-tree-parse.t |  |  |  |  |  |  |  |  |  | 0 | 1 |  |  |  |
| t/backlog-tree-validate.t |  |  |  |  |  |  |  |  |  | 0 | 1 |  |  |  |
| t/backlog-uid.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 3 |
| t/best-practice-resolve.t | 1 |  | 2 | 2 | 2 | 1 |  | 1 |  | 9 |  |  | 3 | 1 |
| t/capture-git-migration.t |  | 2 |  | 2 |  |  |  | 1 |  | 5 | 1 |  |  | 1 |
| t/checkpoint-anchor.t | 1 |  | 1 | 3 |  | 1 |  | 1 |  | 7 |  |  | 13 |  |
| t/checkpoint-commit-attribution.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 4 |
| t/checkpoint-commit-message-file.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 6 |
| t/checkpoint-commit-staging.t |  | 1 |  |  | 1 |  |  |  |  | 2 |  | 3 | 1 |  |
| t/checkpoints-branch-manager.t |  |  |  |  |  |  |  |  |  | 0 |  |  | 2 | 1 |
| t/closure-gate.t | 1 | 1 |  | 2 | 4 | 1 | 3 |  |  | 12 |  | 2 | 3 |  |
| t/common-read-free-text-file.t |  |  |  |  | 1 |  |  |  |  | 1 |  |  | 1 | 2 |
| t/common-resolve-head-sha.t |  |  |  |  |  |  |  |  |  | 0 |  | 1 | 1 |  |
| t/common.t | 3 |  | 1 | 7 | 3 | 1 |  |  | 4 | 19 | 1 |  |  | 1 |
| t/contextinheritance.t |  |  |  | 2 |  |  |  |  |  | 2 |  |  |  |  |
| t/cwf-active-hours.t | 3 |  |  | 5 | 1 |  |  |  |  | 9 |  |  | 1 | 1 |
| t/cwf-apply-artefacts-hooks.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 1 |
| t/cwf-apply-artefacts.t | 1 | 1 |  |  | 1 |  |  |  |  | 3 |  |  | 3 |  |
| t/cwf-check-tree-symlinks.t |  | 1 |  | 1 | 1 |  | 1 |  |  | 4 |  |  | 1 |  |
| t/cwf-claude-settings-merge.t | 2 | 15 |  | 8 | 4 |  |  |  |  | 29 |  |  | 3 | 1 |
| t/cwf-detect-merges.t |  | 1 |  | 2 |  |  |  |  | 5 | 8 |  | 1 | 6 |  |
| t/cwf-manage-check-clean-tree.t |  |  |  | 6 |  |  | 1 |  | 2 | 9 |  |  | 5 |  |
| t/cwf-manage-describe-version.t |  |  |  | 5 |  |  |  | 1 | 2 | 8 |  |  |  |  |
| t/cwf-manage-fix-security.t | 2 | 1 |  | 1 |  |  | 1 |  |  | 5 |  | 1 | 3 | 3 |
| t/cwf-manage-list-releases.t |  |  |  | 1 |  |  |  |  | 2 | 3 |  |  |  |  |
| t/cwf-manage-phase-baseline.t |  |  |  | 2 |  |  |  |  | 2 | 4 |  |  | 3 |  |
| t/cwf-manage-phase-set-history.t |  |  |  | 2 |  |  |  |  |  | 2 |  |  | 5 | 1 |
| t/cwf-manage-resolve-source.t |  |  |  | 1 |  |  |  |  | 2 | 3 |  |  |  |  |
| t/cwf-manage-section-refs-guard.t |  | 1 |  |  |  | 1 |  | 1 | 1 | 4 |  |  | 9 |  |
| t/cwf-manage-update-end-to-end.t |  | 1 |  | 2 |  |  |  |  | 5 | 8 |  | 1 | 7 |  |
| t/cwf-manage-update-migrate.t |  | 1 |  | 2 |  |  |  |  | 5 | 8 |  | 1 | 7 |  |
| t/cwf-manage-update.t | 1 | 1 |  |  | 1 |  |  |  |  | 3 |  |  | 1 |  |
| t/cwf-markdown-reader.t | 3 |  |  | 5 |  |  |  |  |  | 8 | 2 |  | 4 | 4 |
| t/cwf-project-template.t |  | 1 |  |  |  |  |  |  |  | 1 |  |  |  | 2 |
| t/cwf-record-code-review-disposition.t |  |  | 1 |  | 1 | 5 |  |  | 2 | 9 | 1 |  | 2 |  |
| t/cwf-record-finding-resolution.t | 2 |  |  | 1 | 1 |  | 2 |  |  | 6 |  |  | 2 |  |
| t/cwf-set-status.t | 1 |  |  | 2 |  |  |  |  |  | 3 |  | 1 | 1 |  |
| t/cwf-version-bump.t | 1 |  |  | 1 |  |  |  |  |  | 2 |  | 1 | 1 | 1 |
| t/cwf-version-next.t |  |  |  | 1 |  |  |  |  |  | 1 |  | 1 | 1 |  |
| t/cwf-version-tag.t |  |  |  | 2 |  |  |  |  |  | 2 |  | 4 | 8 |  |
| t/dirwalk.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  |  |  |
| t/exec-changeset-reviewers.t |  |  | 1 |  |  |  |  | 1 |  | 2 | 1 | 1 | 7 |  |
| t/fence-converged-sites.t |  |  | 1 |  | 1 |  |  |  |  | 2 |  |  |  | 2 |
| t/fence-convergence.t | 1 | 3 |  |  | 2 |  |  |  |  | 6 |  |  |  | 4 |
| t/find-git-root-worktree.t |  |  |  |  |  |  |  |  |  | 0 |  | 1 | 1 |  |
| t/gitattributes-entry.t |  | 2 |  |  | 1 |  |  |  | 2 | 5 |  |  | 1 | 2 |
| t/githooks-copies.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 1 |
| t/inheritance-task-id.t | 1 |  |  | 2 |  | 1 |  |  |  | 4 |  |  | 1 |  |
| t/install-bash-read-tree.t |  | 1 |  | 2 |  |  |  |  | 5 | 8 |  | 1 | 9 |  |
| t/install-bash-reinstall.t |  | 1 |  | 2 |  |  |  |  | 5 | 8 |  | 2 | 6 | 1 |
| t/installmanifest-integrity.t |  | 1 |  |  |  |  |  |  |  | 1 |  |  |  | 1 |
| t/lib/CWFTest/Fixtures.pm | 1 | 1 |  | 9 | 1 |  |  |  |  | 12 | 2 |  | 3 |  |
| t/markdown-fences.t | 1 |  |  |  |  |  |  | 1 |  | 2 |  |  |  |  |
| t/markdownparser.t | 2 | 2 | 3 | 3 | 1 |  |  |  | 2 | 13 |  |  | 2 | 3 |
| t/migrate-v21-file-order.t | 1 |  |  | 1 |  |  |  | 1 |  | 3 |  |  | 1 |  |
| t/migrate-v21-to-v22.t |  |  |  |  |  |  |  |  |  | 0 |  |  | 2 | 1 |
| t/phase-baseline.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  |  |  |
| t/phase-set-consumers.t |  |  | 3 | 2 |  | 18 |  |  |  | 23 |  |  | 1 |  |
| t/plan-mechanical-check.t | 1 |  | 1 | 2 | 1 | 1 |  |  |  | 6 |  |  | 2 |  |
| t/plan-round-resolve.t |  | 1 |  | 10 | 1 |  |  |  |  | 12 |  | 1 | 7 | 19 |
| t/planning-guard.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  | 3 |  |
| t/pretooluse-bash-tool-check-compose.t |  | 4 |  |  | 6 |  |  |  |  | 10 |  |  | 3 |  |
| t/pretooluse-bash-tool-check.t |  | 4 |  |  | 8 |  |  |  |  | 12 |  |  | 3 | 3 |
| t/pretooluse-changeset-review-capture.t | 1 | 1 | 1 | 4 | 1 | 1 | 1 | 2 |  | 12 | 1 |  | 3 | 1 |
| t/pretooluse-payload-capture.t |  | 4 | 1 | 1 | 5 |  |  |  |  | 11 |  |  | 5 | 1 |
| t/pretooluse-planning-write-guard.t |  | 4 |  |  | 5 |  |  |  |  | 9 |  |  | 5 |  |
| t/pretooluse-sandbox-logging.t |  | 3 |  |  | 2 |  |  |  |  | 5 |  |  | 1 |  |
| t/report-preserve.t |  |  |  | 2 | 1 |  |  |  |  | 3 |  |  | 2 | 1 |
| t/review-report-preserve.t |  | 1 |  | 2 | 1 |  |  |  |  | 4 |  | 1 | 2 | 5 |
| t/review-round-headings.t |  |  | 2 | 1 |  | 1 |  |  |  | 4 |  |  | 5 |  |
| t/review-runs-unaccounted.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 2 |
| t/reviewer-report-contract.t |  |  | 1 |  |  |  |  | 1 |  | 2 |  |  |  |  |
| t/run-marker-contract.t |  |  |  |  |  | 1 |  |  |  | 1 |  |  |  |  |
| t/security-review-changeset-adapters.t |  | 1 |  | 1 |  |  |  |  |  | 2 |  |  |  |  |
| t/security-review-changeset.t | 12 | 9 | 6 | 60 | 8 | 3 | 2 | 3 |  | 103 |  |  | 9 | 1 |
| t/security-review-classify.t | 2 | 1 |  | 5 |  |  |  |  |  | 8 | 2 | 5 | 3 | 2 |
| t/security-review-module.t |  |  |  |  | 2 |  |  |  |  | 2 |  | 1 |  |  |
| t/sessionstart-hooks-check.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 1 |
| t/skill-anchor-drift.t |  |  | 1 |  |  |  |  |  |  | 1 |  |  |  |  |
| t/skill-root-anchor.t | 1 |  |  | 3 |  |  |  |  |  | 4 |  |  | 3 |  |
| t/status-aggregator-walker.t |  |  |  |  |  |  |  |  |  | 0 |  |  | 1 | 8 |
| t/status-missing-phase.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 3 |
| t/status-set-one-read.t | 1 |  |  |  | 1 |  |  |  |  | 2 |  |  |  | 2 |
| t/status-terminality.t |  |  | 2 |  |  |  |  |  |  | 2 |  |  |  |  |
| t/statusaggregator.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  |  |  |
| t/stop-uncommitted-changes-warning.t |  |  |  | 1 |  |  |  |  |  | 1 |  | 1 | 3 |  |
| t/subagentstart-changeset-review-ledger.t |  |  | 4 |  | 1 | 2 |  |  |  | 7 |  | 1 | 1 |  |
| t/subagentstop-changeset-review-capture.t | 1 |  | 3 | 16 | 1 |  | 1 |  |  | 22 | 2 | 2 | 8 |  |
| t/subtask-gate.t | 1 |  |  | 3 |  | 1 |  |  | 4 | 9 |  | 1 | 1 |  |
| t/task-reference-template-version.t |  |  |  | 1 |  |  |  | 1 |  | 2 |  |  |  |  |
| t/task-state.t |  |  | 1 | 2 |  | 9 |  |  |  | 12 | 1 |  | 9 | 9 |
| t/task-type-inference-rubric.t |  |  | 1 |  |  |  |  |  |  | 1 |  |  |  |  |
| t/taskcontextinference.t |  |  |  | 4 |  |  |  |  |  | 4 |  |  | 1 |  |
| t/tasklayout.t |  |  |  | 2 |  |  |  |  |  | 2 |  |  |  |  |
| t/taskpath-parent-branch-ancestry.t |  |  |  |  |  |  |  | 2 |  | 2 |  |  | 2 |  |
| t/taskpath.t | 1 |  |  | 9 |  |  |  |  |  | 10 |  |  | 1 |  |
| t/template-copier-baseline-default.t | 4 |  |  | 2 |  |  |  |  |  | 6 |  | 1 | 3 |  |
| t/template-copier-branch.t |  |  | 1 | 4 |  |  |  |  |  | 5 |  |  | 5 |  |
| t/template-copier-description-file.t |  |  |  |  |  |  |  |  |  | 0 |  |  | 3 | 3 |
| t/template-copier-standing-requirements.t |  |  | 3 | 4 |  | 1 |  | 1 |  | 9 | 1 |  | 6 |  |
| t/template-copier-symlink-refusal.t |  |  | 1 | 13 |  |  |  |  |  | 14 |  |  | 7 |  |
| t/tool-check-compose.t |  |  |  |  |  |  |  |  |  | 0 | 1 |  |  | 1 |
| t/tool-check-registration.t | 1 | 1 |  | 2 | 5 |  |  |  |  | 9 |  |  | 1 |  |
| t/tool-check-seed.t | 1 | 4 |  | 4 | 7 |  |  |  |  | 16 |  |  | 7 | 2 |
| t/userpromptsubmit-context-inject.t | 1 |  |  | 1 |  |  |  | 1 |  | 3 |  |  | 1 |  |
| t/v22-rounds.t | 1 |  |  |  |  |  |  |  |  | 1 |  |  | 6 |  |
| t/validate-agents.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  |  |  |
| t/validate-config.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  |  |  |
| t/validate-consistency.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  | 2 |  |
| t/validate-hooks.t |  |  | 2 |  | 1 |  |  |  |  | 3 |  |  |  |  |
| t/validate-perl-conventions.t |  |  |  |  |  | 1 |  | 3 |  | 4 |  | 17 | 2 |  |
| t/validate-section-refs.t |  |  |  |  |  | 1 |  | 1 |  | 2 |  |  | 4 |  |
| t/validate-security-coverage.t |  | 1 |  | 1 |  |  |  |  |  | 2 |  |  |  |  |
| t/validate-security.t |  | 1 |  |  |  |  |  |  |  | 1 |  |  |  | 1 |
| t/validate-template-refs.t |  |  |  |  |  | 1 |  |  |  | 1 |  |  | 2 |  |
| t/validate-templates-classify-entry.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  |  |  |
| t/validate-templates.t |  |  |  | 1 |  |  |  |  |  | 1 |  |  |  |  |
| t/validate-walker.t |  |  |  |  |  |  |  |  |  | 0 |  |  |  | 1 |
| t/validate-workflow.t | 1 |  |  | 1 |  |  |  |  |  | 2 |  |  |  |  |
| t/version-records-commit-sha.t |  | 1 |  | 2 |  |  |  |  | 5 | 8 |  | 1 | 6 |  |
| t/versioning.t | 1 |  |  | 4 |  |  |  |  |  | 5 |  | 3 | 14 | 1 |
| t/versionrouter.t |  |  |  | 1 |  | 1 |  | 2 |  | 4 |  |  |  |  |
| t/workflow-manager-control.t |  |  | 1 |  |  |  |  |  |  | 1 |  |  | 4 |  |
| t/workflowfiles-v20.t |  |  |  | 2 |  |  |  |  |  | 2 |  |  |  |  |
| t/workflowfiles-v21.t |  |  |  | 2 |  |  |  |  |  | 2 |  |  |  |  |
| t/workflowfiles.t |  |  |  | 5 | 1 |  |  |  |  | 6 |  |  |  |  |
| **total** | 62 | 89 | 54 | 287 | 102 | 54 | 12 | 25 | 55 | **740** | 20 | 63 | 297 | 131 |

### 9c. Tests that write invalid UTF-8 or deliberately non-ASCII fixtures

Invalid UTF-8 / raw high bytes written or fed on purpose (must stay bytes: Fixtures
`write_file` / `run_cmd` stdin):

| file:line | fixture |
|---|---|
| t/alignment-resolve.t:414 | `\xff\xfe` in an Index Entry summary (asserts replacement, :424) |
| t/artefacthelpers.t:315 | `"\x00\x01\xff\nhello"` binary bytes |
| t/common-read-free-text-file.t:140, :165 | `"\xff\n"` via `put` (asserts `not valid UTF-8`) |
| t/cwf-git-hook-dispatch.t:85 | `\0binary\xff` on hook stdin |
| t/cwf-markdown-reader.t:304, :325, :590 | `\xff\xfe` file, same on stdin, lone `\xe9` argv byte (TC-17/18/42) |
| t/review-report-preserve.t:495 | `\xC3\x28 \xFF` in a report (bytes-survive subtest, :485) |
| t/security-review-changeset.t:382, :400, :1007 | `\xff\xfe\x00\x00` binary files in a changeset |
| t/status-aggregator-walker.t:280, :284 | ESC + `\x9b` (C1 CSI) in a dirname and a Status value |
| t/workflowfiles.t:167 | `\xff\xfe` in a wf file body (asserts `unreadable`) |
| t/template-copier-branch.t:170 | `x\xC2\x85y` (NEL) in a `--destination` path |
| t/backlog-manager-argv-utf8.t:86–96 | raw-octet arrows/em dashes and their mojibake forms |

Deliberate non-ASCII characters (wide escapes; text that must round-trip):
`t/active-hours.t:233`, `t/agent-scope-lint.t:205`, `:440`, `t/artefacthelpers.t:65`, `:75`,
`:86`, `t/backlog-manager.t:1392`, `:1581`, `:1583`, `t/backlog-tree-validate.t:173`,
`t/best-practice-resolve.t:172`, `t/checkpoints-branch-manager.t:339`,
`t/closure-gate.t:170`, `:171`, `:1297`, `t/common-read-free-text-file.t:68`, `:76`,
`t/common.t:787`, `t/cwf-claude-settings-merge.t:169`, `t/fence-convergence.t:272–274`,
`:424`, `:435`, `t/markdownparser.t:318`, `:663`, `:671`, `t/plan-mechanical-check.t:617`,
`t/pretooluse-bash-tool-check.t:460`, `t/pretooluse-changeset-review-capture.t:559`, `:560`,
`:692`, `:725`, `t/pretooluse-payload-capture.t:106`, `t/review-report-preserve.t:991`,
`:1126`, `t/run-marker-contract.t:159`, `t/scratch.t:332`, `t/security-review-classify.t:790`,
`:792`, `t/stop-uncommitted-changes-warning.t:27`, `t/subtask-gate.t:622`,
`t/task-reference-template-version.t:90`, `t/task-state.t:1230`, `:1231`, `:1241`, `:1460`,
`:1960`, `:1961`, `t/tasklayout.t:423`, `t/taskpath.t:74`, `:157`, `:635`, `:1204`,
`t/validate-workflow.t:599`, `:639`, `t/workflowfiles-duplicate-phase-letters.t:140`.
Bidi/ESC display cases already present: `t/tasklayout.t:423` (`\x{202E}`),
`t/validate-workflow.t:599`, `:639` (ESC, `\x{202E}`). 119 `.t` files contain some literal
non-ASCII byte (mostly em dashes in comments and test names; not fixtures).

### 9d. t/lib helpers needing change

| file:line | what | change |
|---|---|---|
| t/lib/CWFTest/Fixtures.pm:84–93 | `write_file`: `make_path`, `unlink`, `open '>:raw'`, `print`, checked close, optional `chmod` | thin call to `CWF::IO::write_bytes(..., mode => $mode // <explicit>)`. Note: today's mode is the umask when `$mode` is undef, and the file is unlinked first (replaces a read-only file); `write_bytes` never uses the umask (D7), so Fixtures must pick a default mode and keep the unlink-or-rename semantics |
| t/lib/CWFTest/Fixtures.pm:95–102 | `read_file`: `open '<:raw'`, returns `undef` on failure (scalar) | `read_bytes` in list context; keep the scalar `undef`-on-failure contract in the wrapper (D6: `read_bytes` croaks in scalar context) |
| t/lib/CWFTest/Fixtures.pm:160–188 | `run_cmd`: 3× `File::Temp::tempfile` (:163–165), `binmode $ifh ':raw'` (:166), child STD redirects `open STDIN/STDOUT/STDERR` (:178–180), `exec { $cmd[0] } @cmd` (:181) | named `%IO_BYTES_EXEMPT` entry (D12). The entry must cover the tempfiles and `binmode` too, not only the three child redirects; reads back via `read_file` (:187) |
| t/lib/CWFTest/Fixtures.pm:142, :153 | `reseal`: `JSON::PP->new->decode(read_file(...))` / `->encode` then `write_file` | Latin-1 decode of the manifest today; D4 rule → `read_json`/`write_json` (or decode_text/encode_text around the byte pair) |
| t/lib/CWFTest/Fixtures.pm:532 | `provision_manifest_paths`: `JSON::PP->new->decode(read_file(...))` | as above |
| t/lib/CWFTest/Fixtures.pm:328, :388, :431, :441, :507, :674 | `create_task_dir`, `create_task_chain`, `create_templates_tree` (2), `create_git_repo`, `create_config`: `open '>'` (no layer) + `print` | `write_file` (ASCII content; layer-free open is environment-dependent under `-CD`/`use open`) |
| t/lib/CWFTest/Fixtures.pm:858–860 | `create_fence_fixtures`: `open '>'` + `binmode ':raw'` | `write_file` |
| t/lib/CWFTest/Fixtures.pm:543, :571 | `system('cp', ...)` | list form with literal first arg; passes `no_shell_spawn` shape (t/ is out of that rule anyway) |
| t/lib/CWFTest/Fixtures.pm:556–557 | `File::Temp::tempdir` in `repo_with` | `File::Temp` in io_boundary scope; needs an exemption or a Fixtures temp-dir helper |
| t/lib/CWFTest/GitHooks.pm:60–61 | `write_hashes`: `JSON::PP->new->canonical->encode` (no `->utf8`) then Fixtures `write_file` | D4 rule: `encode_text` the serialisation, or `write_json` |
| t/lib/CWFTest/StatusTree.pm:15, :35 | `use File::Temp qw(tempdir)`; `tempdir(CLEANUP => 1)` | as `repo_with` |
| t/lib/CWFTest/ValidateTree.pm:66 | Fixtures `write_file` caller | none (follows Fixtures) |
| t/lib/CWFTestShim/*.pm, t/lib/reader-inc-probe | no I/O primitive | none |

### 9 notes against the design

- **`File::Temp` in t/**: D1 names `File::Temp` a primitive and D11 adds `t` to
  `@SCAN_ROOTS` under `io_boundary`, but 147 of 164 `.t` files import `File::Temp`
  (712 `tempdir(` calls, 24 `tempfile(`). D12 does not mention it. Either `io_boundary`
  excludes `tempdir` in t/, or CWF::IO/Fixtures exports a temp-dir helper and step 5
  touches ~147 files for it.
- `Test::More->builder` `binmode` (4 files, listed in 9b) is a test-output channel, not file
  I/O; it needs a Fixtures helper or an exemption once t/ is scanned.
- `t/cwf-manage-update.t:52/:59/:82` call `sysopen` to exercise the update lock; they need
  an `%IO_BYTES_EXEMPT` entry like the lock site they test.
- Fixtures `write_file` honours the umask today when no mode is passed; `write_bytes`
  never does (D7), so the thin-wrapper swap is a behaviour change d- must decide.

## 10. Docs to update (D13), plus every other PERL5OPT / -CDSLA / check_perl5opt mention

### 10a. Named in D13

| file:line | Current content | Change |
|---|---|---|
| `docs/conventions/perl.md:4` | Index Entry summary: "`#!/usr/bin/env perl` with `PERL5OPT=-CDSLA`" | Restate (summary drives `alignment-resolve`) — not named in D13 but part of the same file |
| `docs/conventions/perl.md:21-30` | **Runtime I/O flags** bullet (`PERL5OPT=-CDSLA`, settings.json via `cwf-claude-settings-merge`) | Drop; state the new rule (CWF::IO, `init_script`) |
| `docs/conventions/perl.md:160-164` | Paragraph in § Convention explaining `-CDSLA` and the `A` flag (Task 137) | Drop (not named separately in D13, belongs to the same rule) |
| `docs/conventions/perl.md:166-184` | § Why (Too late for -CDSLA, shebang variance, single source of truth; `use utf8` vs PERL5OPT at :180-184) | Drop the PERL5OPT rationale; keep the shebang-portability and `use utf8` points reworded |
| `docs/conventions/git-path-output.md:28` | "Combined with the universal `PERL5OPT=-CDSLA` (which decodes the captured …" | Reword to CWF::IO bytes-for-paths (D3) |
| `INSTALL.md:352-382` | § 3 "Unicode support (PERL5OPT)" | Remove/replace |
| `INSTALL.md:519` | Troubleshooting: "Set `PERL5OPT="-CDSLA"` as described in Post-Install Setup step 3" | Beyond D13 list (same file, different section); goes with § 3 |
| `.claude/skills/cwf-init/SKILL.md:81` | Note: CWF-required env vars (`PERL5OPT`) merged by step 6d | Update. Note: `.claude/skills` is write-denied in this session's sandbox |
| `.claude/skills/cwf-init/SKILL.md:132-133` | § 7 "PERL5OPT (no user action)" | Remove |
| `.claude/skills/cwf-init/SKILL.md:186` | Checklist "PERL5OPT merged into project `.claude/settings.json`" | Remove |
| `.cwf/docs/skills/security-review.md:656` | "The universal Perl rules (`#!/usr/bin/env perl`, `PERL5OPT=-CDSLA`, `use utf8;`)" | Reword |
| `.cwf/docs/reference/cwf-markdown-reader.md:88` | "STDIN is read `:raw` and decoded the same way: under `PERL5OPT=-CDSLA` it …" | Reword |
| `.cwf/lib/CWF/Validate/PerlConventions.pm:17-26` | Header rule map: Source-pragma ("under PERL5OPT=-CDSLA", :21) and Shebang ("Runtime I/O flags belong in PERL5OPT (the canonical value is '-CDSLA')", :25-26) | Reword; the map also needs ROW 7 "Interpolation" (:43-44) retired and `io_boundary`/`no_shell_spawn` added (D11) |
| `.cwf/lib/CWF/Validate/PerlConventions.pm:696-700` | Shebang-check comment ("Runtime I/O flags belong in PERL5OPT") | Reword |
| `.cwf/lib/CWF/Validate/PerlConventions.pm:705` | Shebang fix message: "…conflict with PERL5OPT. Set PERL5OPT=-CDSLA in your environment for UTF-8 I/O and @ARGV decoding" | Reword |
| `.cwf/scripts/command-helpers/cwf-claude-settings-merge:4-5, 27, 58, 635-639, 676-700, 913` | Header comments, usage text (:58 "ensures env.PERL5OPT is set"), `$CANONICAL_PERL5OPT = '-CDSLA'` (:639), merge sub add-if-absent / warn-on-mismatch (:676-700), comment at :913 | Remove add and warnings (D13); existing value left in place. Comments at :642, :659 reference `$CANONICAL_PERL5OPT` and need rewording |

### 10b. Beyond the D13 list

| file:line | Mention | Note |
|---|---|---|
| `.cwf/lib/CWF/Validate/PerlConventions.pm:652` | `use utf8` fix message: "…silently double-encode under PERL5OPT=-CDSLA" | Beyond D13 list; reword |
| `.cwf/lib/CWF/Common.pm:5` | Module header: "shared functionality like PERL5OPT configuration checking" | Beyond D13 list |
| `.cwf/lib/CWF/Common.pm:43-61` | `check_perl5opt` definition (sub at :46) and its comment | Removed by D13 |
| `.cwf/lib/CWF/Common.pm:17` | `@EXPORT_OK` includes `check_perl5opt` | Removed by D13 |
| `.cwf/lib/CWF/Common.pm:786` | `_append_line` comment: "do not call check_perl5opt, and -CDSLA's `L`…" | Beyond D13 list; moves to CWF::IO with `append_text` |
| `.cwf/lib/CWF/Common.pm:1987-1989, 1995, 1999-2004` | POD SYNOPSIS and `=head2 check_perl5opt()` | Beyond D13 list; delete |
| `.cwf/lib/CWF/MarkdownParser.pm:229` | Comment: ambient lax `:utf8` from PERL5OPT=-CDSLA | Beyond D13 list (D4 "comments that argue the old way") |
| `.cwf/lib/CWF/MarkdownParser.pm:772` | POD: "This project sets PERL5OPT=-CDSLA, so those handles are decoded" | Beyond D13 list |
| `.cwf/lib/CWF/TaskState.pm:5752-5753, 5791` | Comments on ambient PERL5OPT / -CDSLA | Beyond D13 list |
| `.cwf/scripts/command-helpers/context-inheritance-v2.1:221` | "->utf8 is deliberately NOT set: PERL5OPT=-CDSLA already puts a UTF-8 layer" | Beyond D13 list; JSON site argument (D4) |
| `.cwf/scripts/command-helpers/context-manager.d/hierarchy:67` | "No ->utf8, since -CDSLA already puts a UTF-8 layer on STDOUT." | Beyond D13 list (D4) |
| `.cwf/scripts/command-helpers/template-copier-v2.1:834-835, 907` | Comments on PERL5OPT=-CDSLA layers / check_perl5opt | Beyond D13 list |
| `.cwf/scripts/command-helpers/cwf-check-tree-symlinks:23` | "rely on the harness-injected PERL5OPT=-CDSLA for @ARGV decoding" | Beyond D13 list |
| `.cwf/scripts/command-helpers/cwf-detect-merges:30` | "harness-injected PERL5OPT" | Beyond D13 list |
| `.cwf/scripts/command-helpers/cwf-markdown-reader:22, 110, 227` | Comments on -C / PERL_UNICODE / PERL5OPT layers | Beyond D13 list |
| `.cwf/scripts/command-helpers/cwf-record-reviewers:30` | "PERL5OPT's -CS would encode it twice" | Beyond D13 list |
| `.cwf/scripts/command-helpers/plan-round-resolve:1091, 1137` | Comments on PERL5OPT=-CDSLA | Beyond D13 list |
| `.cwf/scripts/command-helpers/review-report-preserve:85` | "PERL5OPT's -CS layer would encode it twice" | Beyond D13 list |
| `.cwf/scripts/command-helpers/task-workflow.d/delete:325` | "the old pipe decoded via PERL5OPT" | Beyond D13 list |
| `docs/conventions/git-path-output.md:80` | See-also: "universal Perl rules (shebang, PERL5OPT, …" | Beyond D13 list |
| `scripts/install.bash:346` | Comment: "Merge .claude/settings.json (PERL5OPT + Bash allowlist + Stop hooks)" | Beyond D13 list |
| `.claude/settings.json:3` | `"PERL5OPT" : "-CDSLA"` | Left in place per D13 (parent 303 decides); write-denied in sandbox anyway |
| `t/common.t:14, 17-48, 260` | `check_perl5opt` import and three subtests; comment | Beyond D13 list; tests removed with the sub |
| `t/cwf-claude-settings-merge.t:373-462, 706` | TC-U7, U8, U9, U11, U12, dry-run warn case, (b) at :706 | Beyond D13 list; rewrite for "no longer adds/warns" |
| `t/install-bash-reinstall.t:13, 180-181` | Asserts `"PERL5OPT": "-CDSLA"` merged | Beyond D13 list; assertion inverts or drops |
| `t/backlog-manager-argv-utf8.t:8-12, 52-60` | Test premised on PERL5OPT=-CDSLA being the contract | Beyond D13 list; re-premise on `init_script` |
| `t/validate-perl-conventions.t:241, 309-313` | TC-U10 hardcoded -CDSLA shebang rejected | Beyond D13 list; still valid (shebang rule stays), message text may change |
| `t/workflowfiles-v21.t:511-512` | Comment cites `check_perl5opt` | Beyond D13 list |
| `t/template-copier-standing-requirements.t:88-105, 177-189` | TC-M runs copier with PERL5OPT deleted | Beyond D13 list; still meaningful (now the default case) |
| `t/capture-git-migration.t:232, 245`; `t/fence-convergence.t:263-264`; `t/template-copier-symlink-refusal.t:567`; `t/workflowfiles-duplicate-phase-letters.t:137`; `t/cwf-markdown-reader.t:577-591` | Comments / env setups referencing ambient -CDSLA | Beyond D13 list; comment rewording only (cwf-markdown-reader.t clears PERL5OPT deliberately) |
| `t/phase-set-consumers.t:22-30, 74-77`; `t/status-aggregator-walker.t:269`; `t/task-workflow-delete-containment.t:74`; `t/taskpath.t:1372`; `t/cwf-active-hours.t:105, 203`; `t/tool-check-seed.t:529`; `t/lib/CWFTestShim/BrokenTreeAt.pm:6`; `t/lib/CWFTestShim/HideDuringWalk.pm:7` | PERL5OPT used as a `-M` shim-loading channel | Unaffected (not the I/O flag), except phase-set-consumers.t:30, :74 comments about preserving ambient -CDSLA |

### 10c. `check_perl5opt` definition and calls

Definition: `.cwf/lib/CWF/Common.pm:46` (exported at :17; POD :1987-2004).

Calls (17, matching D13):

| # | file:line |
|---|---|
| 1 | `.cwf/scripts/command-helpers/alignment-resolve:94` |
| 2 | `.cwf/scripts/command-helpers/best-practice-resolve:60` |
| 3 | `.cwf/scripts/command-helpers/context-manager.d/hierarchy:30` |
| 4 | `.cwf/scripts/command-helpers/context-manager.d/inheritance:21` |
| 5 | `.cwf/scripts/command-helpers/context-manager.d/location:10` |
| 6 | `.cwf/scripts/command-helpers/context-manager.d/version:25` |
| 7 | `.cwf/scripts/command-helpers/plan-mechanical-check:66` |
| 8 | `.cwf/scripts/command-helpers/plan-round-resolve:274` |
| 9 | `.cwf/scripts/command-helpers/review-report-preserve:67` |
| 10 | `.cwf/scripts/command-helpers/security-review-changeset:169` |
| 11 | `.cwf/scripts/command-helpers/task-workflow.d/create:15` |
| 12 | `.cwf/scripts/command-helpers/task-workflow.d/delete:41` |
| 13 | `.cwf/scripts/command-helpers/task-workflow.d/next-num:28` |
| 14 | `.cwf/scripts/command-helpers/template-copier-v2.1:950` (inside a sub, not at entry) |
| 15 | `.cwf/scripts/command-helpers/workflow-manager.d/control:32` |
| 16 | `.cwf/scripts/command-helpers/workflow-manager.d/gate:31` |
| 17 | `.cwf/scripts/command-helpers/workflow-manager.d/status:21` |

Plus test calls in `t/common.t:26, 36, 47`.

## 11. Hash-recorded files touched (D15)

`.cwf/security/script-hashes.json` records 144 entries: 42 `CWF::` modules, 61 Perl scripts
plus 2 `.sh`, 10 agent definitions, and 29 docs/templates/manifest. Lib modules have no
`permissions` key (memory: stay 0600); scripts are restored to their recorded mode.

| touched by | recorded? | files |
|---|---|---|
| §1 lib sites / helper moves / imports | yes, all | `CWF::ActiveHours`, `CWF::ArtefactHelpers`, `CWF::Backlog`, `CWF::CommittedStore`, `CWF::Common`, `CWF::ContextInheritance::Core`, `CWF::GitHooks`, `CWF::MarkdownParser`, `CWF::PhaseBaseline`, `CWF::PhaseSetHistory`, `CWF::ReportPreserve`, `CWF::ReviewCapture`, `CWF::SecurityReview`, `CWF::TaskContextInference`, `CWF::TaskPath`, `CWF::TaskStack`, `CWF::TaskState`, `CWF::Validate::Agents`, `CWF::Validate::Config`, `CWF::Validate::Consistency`, `CWF::Validate::Hooks`, `CWF::Validate::PerlConventions`, `CWF::Validate::SectionRefs`, `CWF::Validate::Security`, `CWF::Validate::TemplateRefs`, `CWF::VersionRouter` (§3), `CWF::Versioning`, `CWF::WarningBaseline`, `CWF::WorkflowFiles` — **29** |
| §7 `init_script()` (every script), §1c, §3 | yes, all | all **61** Perl scripts under `.cwf/scripts` (§7 table) |
| §10 docs | `.cwf/docs/skills/security-review.md` (key `skill-doc-security-review`): **yes**; `.cwf/docs/reference/cwf-markdown-reader.md` (key `helper-reference-cwf-markdown-reader`): **yes** | 2 |
| §10 docs | no | `docs/conventions/perl.md`, `docs/conventions/git-path-output.md`, `INSTALL.md`, `.claude/skills/cwf-init/SKILL.md` (write-denied in this session's sandbox), `scripts/install.bash`, `.claude/settings.json` |
| §9 | no | everything under `t/` and `t/lib/` |
| new | to add (D15) | `.cwf/lib/CWF/IO.pm`, same entry shape as the other `CWF::` modules. `.cwf/install-manifest.json` lists no `lib/CWF` path, so it needs no entry |

Untouched recorded modules: `CWF::DirWalk`, `CWF::Options`, `CWF::PlanningGuard`,
`CWF::StatusAggregator::Core`, `CWF::SubtaskGate`, `CWF::TaskLayout`, `CWF::ToolCheck`,
`CWF::ToolCheck::Plugin::{AgentScope,BashRules}`, `CWF::Validate::{Templates,Workflow}`,
`CWF::WorkflowFiles::{V20,V21}` (no primitive found in them; `opendir` aside).

## Totals

| section | sites / rows | by D16 step |
|---|---|---|
| 1a D1 helpers moved | 10 rows | 1 (M) |
| 1b lib primitive sites | 63 rows | 3: 59; 2/3: 1 (`review_block_set` via `_read_lines`); 6a: 1 (`VersionRouter.pm:74`); X: 2 (`TaskStack.pm:219`, `PerlConventions.pm:678`) |
| 1c script/hook primitive sites | 98 rows | 4: 96; X: 1 (`cwf-manage:369`); 4 or X: 1 (`cwf-git-hook-dispatch` `run_part`) |
| 1b+1c D8 | 57 reads gain protection (`+P`), 5 have it already (`=P`) | — |
| 1d `%IO_BYTES_EXEMPT` candidates | 7: 3 named in the design (2 locks, `run_cmd`); 4 not (`t/cwf-manage-update.t` lock tests, `PerlConventions.pm:678`, `SecurityReview` pipes, `run_part`) | X |
| helper callers (import change) | 35 lib + 46 script call lines listed | 3 / 4 |
| 2 JSON | 47 rows | 3: 14; 4: 33 |
| 3 system/exec | 30 sites in 23 rows; 10 fail `no_shell_spawn`; **6 live shell paths** | 6a: 10 (3 already named: `Common.pm:296` in D1, `create:20` and `cwf-manage:450` in D11) |
| 4 scalar capture callers | 2 propagating wrappers, 1 relying on `''` (`plan-mechanical-check:237`) | 4 |
| 5 `printable` | 48 calls / 47 lines; 1 moves to `display` (`backlog-manager:1267`) | 3: 19 lib; 4: 29 scripts |
| 6 gating hooks | 3 | 4 |
| 7 scripts needing `init_script()` | 61 (17 `check_perl5opt`, 6 binmode STD, 3 decode `@ARGV`) | 4 |
| 8 Pod::Text | 5.01 here; 3.18 on the documented minimum (5.20) | d- check |
| 9 t/ | 97 generic + 26 domain local helpers; 740 `open`; 20 `binmode`; 63 backtick; ~20 invalid-UTF-8 fixtures; 147 files use `File::Temp` | 5 |
| 10 docs | 15 named-in-D13 rows, 31 beyond | 6 |
| 11 hashed | 29 lib + 61 scripts + 2 docs re-hashed; 1 new (`IO.pm`) | per commit |
