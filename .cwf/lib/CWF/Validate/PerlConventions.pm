package CWF::Validate::PerlConventions;
#
# CWF::Validate::PerlConventions - Perl convention checker
#
# Walks .cwf/lib/, .cwf/scripts/ and the installed git hooks once, and asserts
# the conventions in:
#
#   - Universal Perl rules:  docs/conventions/perl.md
#   - Git path-handling:     docs/conventions/git-path-output.md
#   - Phase-set contract:    .cwf/docs/abstractions/central-template-pool.md
#
# Rules. Most of these live in @SOURCE_RULES below and are described there,
# one row each; this list names them so a reader arriving at the file sees the
# whole set, and it has to be extended when a row is. It was already two rows
# behind when Row 6 was added, which is what a second copy of a list does — the
# rows are the source of truth, this is the map.
#
#   - Source-pragma:  every Perl file (script or module) declares 'use utf8;'
#                     unconditionally. Enforced on all files, regardless of
#                     whether non-ASCII bytes are currently present, so that
#                     a literal added later is read as the characters it
#                     shows, not as their UTF-8 bytes (the Task 115 failure
#                     mode).
#   - Shebang:        every Perl script in scan roots uses '#!/usr/bin/env perl'.
#                     Flags on the kernel shebang line are rejected; decoding
#                     the standard streams and @ARGV is CWF::IO::init_script's
#                     job.
#   - Git -z:         any script that *captures* output from a path-emitting
#                     git subcommand (status, diff, ls-files, diff-tree,
#                     diff-index) passes -z to that invocation.
#   - Phase set:      no file calls get_workflow_files; the phase set is read
#                     through phase_set, which reports whether it could be
#                     determined at all. Exemptions in %PHASE_SET_EXEMPT.
#                     (@SOURCE_RULES row 1; row 2 adds "through the owner, not
#                     a version backend", row 3 "one task-type sniff".)
#   - State context:  state_done/state_achievable are called in scalar context.
#                     (@SOURCE_RULES row 4.)
#   - Line model:     no `split /\n/` on file contents; `split /^/` preserves
#                     terminators. Exemptions in %LINE_MODEL_EXEMPT.
#                     (@SOURCE_RULES row 5.)
#   - Enumeration:    no call to Perl's csh-splitting built-in glob; directories
#                     are enumerated with opendir/readdir. No exemption set.
#                     (@SOURCE_RULES row 6.)
#   - Task tree:      the walker's primitives are called from CWF::TaskPath
#                     only; everything else walks through walk_task_tree.
#                     (@SOURCE_RULES row 8.)
#   - Shell:          no process is spawned through a shell, CWF::IO
#                     included. Replaces row 7, which caught git captures
#                     alone. (@SOURCE_RULES row 9.)
#   - I/O boundary:   file and process I/O goes through CWF::IO; the raw calls
#                     that stay are in %IO_BYTES_EXEMPT. (@SOURCE_RULES row 10.)
#   - Fail closed:    a file or directory that cannot be read, a symlink, or
#                     source the scanner cannot read is a violation, never a
#                     pass (fields unreadable, unparsed).
#
# Files in @GRANDFATHERED are exempted from the Git -z rule only (not from
# the source-pragma or shebang rules). The allowlist is hard-coded to
# prevent comment-marker bypass — adding entries requires editing this file
# and is therefore visible in code review.
#
# Usage:
#   use CWF::Validate::PerlConventions qw(validate);
#   my @violations = validate($git_root);
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Errno ();
use File::Find ();
use File::Spec;
use List::Util ();
use CWF::IO qw(read_bytes);
use CWF::TaskPath ();
use Pod::Checker ();

our @EXPORT_OK = qw(validate);

# Files that predate the convention. Each entry is a path relative to git_root.
# Adding to this list is intentionally a source edit — visible in code review.
our @GRANDFATHERED = (
    '.cwf/scripts/hooks/stop-stale-status-detector',
);

# Subtrees to scan, relative to git_root.
our @SCAN_ROOTS = ('.cwf/scripts', '.cwf/lib/CWF');

# Files permitted to call get_workflow_files directly. Same idiom and same
# reasoning as @GRANDFATHERED: hard-coded, so adding one is a source edit
# visible in review rather than a comment marker anybody can drop in.
#
# These are not legacy — each has a stated reason to sit below the contract:
#   V20.pm             its own phase_set is the wrapper; this is the callee.
#
# TemplateRefs.pm was REMOVED from this list in Task 265, in the same commit
# that removed its two direct backend calls. It now asks the owner for the
# union (CWF::TaskLayout::phase_names_union) and makes no get_workflow_files
# call at all, so the exemption protected nothing — and the comment below says
# exactly why that is the condition to remove one on. Its fail-closed die is
# unaffected: it still refuses to run on an under-populated set, which is what
# the exemption was originally reasoned from.
#
# NOT listed, deliberately: WorkflowFiles/V21.pm, TaskState.pm, TaskLayout.pm,
# and this file. V21 names the function only in its SYNOPSIS and =head2, both of
# which the POD stripper removes before the match; TaskState no longer calls it
# at all; TaskLayout calls phase_set, which is the rule rather than an exception
# to it; and this file's own mentions are comments (stripped) or message strings
# written without parentheses, so none is call-shaped. An exemption that
# protects nothing is a claim about the code that stops being true quietly — and
# the enforcing file exempting itself is the worst place to keep a blind spot.
our %PHASE_SET_EXEMPT = map { $_ => 1 } (
    '.cwf/lib/CWF/WorkflowFiles/V20.pm',
);

# Sites where `split /\n/` is CORRECT, each with its reason. Same idiom and
# same reasoning as @GRANDFATHERED: hard-coded, so adding one is a source edit
# visible in review.
#
# This header used to read "on file contents", which three of the four entries
# below contradict -- they split command output. The source of the bytes was
# never what the list turned on; the DISCRIMINATOR below is.
#
# The rule cannot see intent, and that is the point of the list rather than a
# defect in it: a genuinely new command-output split is EXPECTED to be added
# here with its reason. Visible, cheap, and reviewable.
#
# The discriminator (docs/conventions/perl.md): a split owes the file's line
# model when its output is written back, or when positions in it are reported
# as `line N`. It owes nothing when it classifies and discards, because no
# terminator survives into the answer. Every entry below is the second kind.
our %LINE_MODEL_EXEMPT = map { $_ => 1 } (
    # The verdict verifier at a trust boundary. Its patterns already tolerate a
    # retained terminator, so converting it would be behaviour-neutral — which
    # is the argument AGAINST: it costs a hash refresh and a re-review of a
    # security-critical parser to buy nothing.
    '.cwf/scripts/command-helpers/security-review-classify',
    # The same verdict verifier: `classify_text` moved into this module in
    # Task 274, when `review-report-preserve` became a second consumer of the
    # discovery enumeration. The exemption moves with the code — the argument
    # above is about what the parser does, not about which file it lives in.
    '.cwf/lib/CWF/SecurityReview.pm',
    # `git worktree list` output; governed by docs/conventions/git-path-output.md.
    '.cwf/lib/CWF/TaskContextInference.pm',
    # git command output, same governance.
    '.cwf/scripts/command-helpers/security-review-changeset',
    # A plan DOCUMENT's text, not git output -- `read_deletes` splits the plan
    # file's contents scanning for the `- **Deletes**:` line. It is exempt
    # under the same discriminator (it classifies and discards, so no
    # terminator reaches the answer) but for a different reason from the two
    # above, and it is the reason a later reviewer re-checks the entry against.
    '.cwf/scripts/command-helpers/plan-mechanical-check',
    # git command output and git's own object format (a commit's headers use a
    # bare newline by definition, and are rejoined with one).
    '.cwf/scripts/command-helpers/cwf-history-scrub',
    # `for-each-ref` output and a tag object's header/body split (git's format).
    '.cwf/scripts/command-helpers/cwf-privgrep',
);

# The owner of the phase-set/task-directory pair (TaskLayout), the phase-set
# producer family beneath it (WorkflowFiles and its V20/V21 backends), and the
# task-directory producer (TaskPath) -- five files, two families. These are
# where the derivations legitimately live, so the rules below must not fire on
# them: a rule that flags its own implementation is a rule everybody learns to
# ignore.
our %PHASE_SET_OWNER = map { $_ => 1 } (
    '.cwf/lib/CWF/TaskLayout.pm',
    '.cwf/lib/CWF/WorkflowFiles.pm',
    '.cwf/lib/CWF/WorkflowFiles/V20.pm',
    '.cwf/lib/CWF/WorkflowFiles/V21.pm',
    '.cwf/lib/CWF/TaskPath.pm',
);

# Call exemptions, KEYED ON FILE **AND** ON THE CALL ITSELF, for the Git -z rule
# and the I/O boundary rule; _call_exempt reads both.
#
# A file-keyed entry would switch a rule off for the whole file, including its
# compliant calls and every one written afterwards. Same reasoning as
# @GRANDFATHERED otherwise: hard-coded, so adding one is a source edit visible in
# review, and each carries its reason.
#
# An entry is { call => qr/.../, sub => NAME, count => N }:
#   call   matched against the call's text, from its name to its end, so a
#          variant of an exempt call is not exempt by accident;
#   sub    the enclosing named sub, when given;
#   count  how many calls the entry exempts, default 1, so textually identical
#          calls can be exempted on purpose.
# An entry matching more calls than its count is exemption_ambiguous and one
# matching fewer is exemption_unused, as is an entry for a file the walk never
# reached: a stale entry cannot sit waiting to exempt a new call.

# Git -z: a capture is exempt only when NO PATH LIST IS PARSED out of its
# output. Each pattern matches the WHOLE argument list, so a later call that
# copies the exempt call's flags and adds a path-emitting one is not exempt.
our %GIT_Z_CALL_EXEMPT = (
    '.cwf/scripts/command-helpers/security-review-changeset' => [
        # The changeset body: a patch is captured and written out whole. Nothing
        # splits a path out of it, and -z would change the diff format the
        # reviewers read.
        { call => qr/\bcapture_git\s*\(\s*{\s*%\$isolated\s*}\s*,\s*'diff'\s*,\s*'--no-color'\s*,\s*'--no-renames'\s*,\s*'--no-ext-diff'\s*,\s*'--no-textconv'\s*,\s*\$anchor\s*,\s*\$end\s*,\s*'--'\s*,\s*\@CHAIN\s*\)/ },
    ],
    '.cwf/scripts/command-helpers/plan-round-resolve' => [
        # The uncommitted plan change: a patch, written out whole as above.
        { call => qr/\bcapture_git\s*\(\s*\{\s*%\$opt\s*,\s*chdir\s*=>\s*\$deriv\s*,\s*stderr\s*=>\s*'discard'\s*\}\s*,\s*'diff'\s*,\s*'--no-index'\s*,\s*\@LOG_DIFF_HARDENING\s*,\s*'--'\s*,\s*"head\/\$plan_rel"\s*,\s*"work\/\$plan_rel"\s*\)/ },
    ],
);

# I/O boundary: the raw calls that stay, each for a reason CWF::IO cannot serve.
our %IO_BYTES_EXEMPT = (
    '.cwf/scripts/cwf-manage' => [
        # The update lock is returned as a handle held for the rest of
        # cmd_update, which CWF::IO::with_flock's scoped callback cannot express.
        { sub => 'acquire_update_lock',
          call => qr/\Asysopen\(\$fh, \$path, O_RDWR \| O_CREAT \| O_NOFOLLOW, 0600\)\z/ },
        # A digest of what a link points at: the recorded hash is of the
        # target, so the read follows. Same reason as Security.pm's _sha256.
        { sub => 'compute_install_manifest_sha',
          call => qr/\ACWF::ArtefactHelpers::compute_file_sha256\("\$git_root\/\.cwf\/install-manifest\.json",\s*follow => 1\)\z/ },
        # The same manifest, read once for its pin check and its runtime paths
        # (Task 313.3): it must follow as the digest above does, or a symlinked
        # manifest that validate accepts would be refused by update.
        { sub => 'cmd_update',
          call => qr/\Aread_bytes\("\$git_root\/\.cwf\/install-manifest\.json", follow => 1\)\z/ },
        { sub => '_apply_recorded_perms',
          call => qr/\ACWF::ArtefactHelpers::compute_file_sha256\(\$abs, follow => 1\)\z/ },
    ],
    # The validator's own POD report, written to memory, not to a file.
    '.cwf/lib/CWF/Validate/PerlConventions.pm' => [
        { sub => '_check_conventions', call => qr/\Aopen my \$sink, '>', \\\$report\z/ },
    ],
    # The integrity check hashes a link's target, as the manifest records it.
    '.cwf/lib/CWF/Validate/Security.pm' => [
        { sub => '_sha256',
          call => qr/\ACWF::ArtefactHelpers::compute_file_sha256\(\$_\[0\], follow => 1\)\z/ },
    ],
    # An installed convention or abstraction doc may be a link, and its
    # target is the text that is read.
    '.cwf/scripts/command-helpers/alignment-resolve' => [
        { sub => '', call => qr/\Aread_bytes\(\$s->\{path\}, follow => 1\)\z/ },
    ],
    # The hooks move reads the user's hook through a link, as git runs it.
    '.cwf/scripts/command-helpers/cwf-apply-artefacts' => [
        { sub => '_hooks_move_refusal', call => qr/\Abytes_or_die\(\$path, follow => 1\)\z/ },
        { sub => '_hooks_move',         call => qr/\Abytes_or_die\(\$path, follow => 1\)\z/ },
    ],
    # The user's Claude settings may be a dotfile manager's link, and Claude Code
    # reads its target. Only scanned for one value; nothing is written.
    '.cwf/scripts/command-helpers/cwf-claude-settings-merge' => [
        { sub => 'warn_on_missing_question_timeout',
          call => qr/\Aread_bytes\(\$path, follow => 1\)\z/ },
    ],
    # A part's stdin is the hook's input, fed through a pipe. CWF::IO's spawn
    # helpers have no way to feed a child's stdin.
    '.cwf/scripts/command-helpers/cwf-git-hook-dispatch' => [
        { sub => 'run_part', call => qr/\Apipe\(my \$r, my \$w\)\z/ },
        { sub => 'run_part', call => qr/\Aopen\(STDIN, '<&', \$r\)\z/ },
        { sub => 'run_part', call => qr/\Abinmode \$w, ':raw'\z/ },
    ],
    # One long-running `git cat-file --batch` fed object names and read for
    # their bytes: a whole history is too many objects for a capture each and
    # too large for one capture, and CWF::IO has no two-way pipe.
    '.cwf/scripts/command-helpers/cwf-history-scrub' => [
        { sub => '', call => qr/\AIPC::Open2 \(\)\z/ },
        { sub => 'cat_file_batch',
          call => qr/\Aopen2\(my \$out, my \$in, 'git', '-C', \$dest, '--no-replace-objects', 'cat-file', '--batch'\)\z/ },
        { sub => 'cat_file_batch', call => qr/\Abinmode \$in\z/ },
        { sub => 'cat_file_batch', call => qr/\Abinmode \$out\z/ },
    ],
    # The reader names a file the user asked for, which may be a link.
    '.cwf/scripts/command-helpers/cwf-markdown-reader' => [
        { sub => 'read_file', call => qr/\Aread_bytes\(\$path, follow => 1\)\z/ },
    ],
    # The exclusive publish must tell EEXIST from any other failure, which
    # write_bytes, dying on every failure alike, cannot.
    '.cwf/scripts/command-helpers/tool-check-seed' => [
        { sub => 'atomic_write',
          call => qr/\Asysopen\(my \$fh, \$tmp, O_CREAT \| O_EXCL \| O_WRONLY, 0600\)\z/ },
        { sub => 'atomic_write', call => qr/\Abinmode\(\$fh, ':raw'\)\z/ },
    ],
);

# The source rules, as a table rather than as a run of bespoke `if` blocks. They
# began as phase-set rules and are no longer only that (Row 5 is the line model,
# Row 6 is directory enumeration), so the name says what the table IS: one
# call-shaped rule per row, over the same scan roots, walked once.
#
# Every row matches against COMMENT-AND-POD-STRIPPED source, so a comment or a
# =head2 cannot satisfy one, and every row is CALL- or USE-SHAPED rather than
# name-presence: a `sub` definition and a qw() export entry lack the paren.
#
# Each row's reasoning is carried as a comment on the row, not compressed into
# its message string. The message tells an author what to do; the comment tells
# the next maintainer why the rule exists, and those are different readers.
our @SOURCE_RULES = (
    # ROW 1 (Task 264) — call phase_set, not get_workflow_files.
    #
    # get_workflow_files returns a bare arrayref, so an EMPTY set and one that
    # could NOT BE DETERMINED arrive as the same value. CWF::SubtaskGate read
    # the first as "this child is terminal" and opened the parent's closure gate
    # on the second. phase_set carries `determined` and cannot be read that way
    # by accident.
    {
        field   => 'phase_set_contract',
        pattern => qr/\bget_workflow_files\s*\(/,
        exempt  => sub { $PHASE_SET_EXEMPT{ $_[0] } },
        # No parentheses in either literal. With them, this very string is the
        # only text in the file matching the rule's own pattern, and the file
        # has to exempt itself from the rule it enforces — a blind spot bought
        # for two characters.
        actual   => 'a get_workflow_files call',
        expected => 'a phase_set call',
        fix      => sub {
            "Call phase_set instead of get_workflow_files in $_[0] — a bare arrayref cannot distinguish an empty phase set from one that could not be determined, and consumers read the first as 'terminal' (see .cwf/docs/abstractions/central-template-pool.md)."
        },
    },

    # ROW 2 (Task 265) — reach the phase set through the owner, not a backend.
    #
    # Row 1 stops the wrong SHAPE of answer; this stops the right shape obtained
    # by the wrong route. A consumer calling V21::phase_set directly gets a
    # correct hashref and then has to pick the backend, detect the format and
    # sniff the type itself — which is the four-ingredient assembly Task 265
    # removed from eleven consumers, and every one of those four had drifted.
    {
        field   => 'phase_set_owner',
        pattern => qr/\bCWF::WorkflowFiles::V2[01]::(?:phase_set|get_workflow_files)\s*\(/,
        exempt  => sub { $PHASE_SET_OWNER{ $_[0] } },
        actual   => 'a direct version-backend call',
        expected => 'a CWF::TaskLayout call',
        fix      => sub {
            "Call CWF::TaskLayout::resolve or ::compare in $_[0] rather than a version backend directly — the backend answers for a TYPE, and picking the backend, detecting the format and sniffing the type are exactly the derivations the owner exists to hold (see .cwf/docs/glossary.md#layout)."
        },
    },

    # ROW 3 (Task 265) — the task-type sniff has one implementation.
    #
    # KEYED ON SHAPE, NOT ON THE LITERAL PATTERN. Three copies of this sniff
    # existed and all three were written `/^[0-9.]+-([a-z]+)-/`, but this
    # project's own convention is \A/\z anchors, so a row keyed to `^` would
    # miss the next copy — the first one written to house style. A
    # one-character gap in a rule written to catch a recurrence is not a net,
    # it is a hole. The row matches either anchor, the numeric-dotted prefix,
    # and the type capture.
    {
        field   => 'task_type_sniff',
        pattern => qr/(?:\^|\\A)\[0-9\.\]\+-\(\[a-z\]\+\)-/,
        exempt  => sub { $PHASE_SET_OWNER{ $_[0] } },
        actual   => 'a hand-written task-type sniff',
        expected => 'a CWF::TaskPath::task_type_of call',
        fix      => sub {
            "Call CWF::TaskPath::task_type_of in $_[0] rather than matching the dirname here — every previous copy of this sniff ended `||= 'feature'`, which is how a directory name that does not parse got measured against somebody else's phase set."
        },
    },

    # ROW 4 (Task 265) — state_done/state_achievable are scalar-context only.
    #
    # The contract is stated in CWF::TaskState's POD, and a prose contract binds
    # nobody. This is the one part of it that IS call-shaped and therefore
    # mechanically checkable: `my @x = state_done(...)` assigns in list context,
    # where the functions' `undef` becomes a ONE-ELEMENT LIST CONTAINING UNDEF —
    # which is TRUE. So `if (my @r = state_done($d))` succeeds precisely when
    # the answer is "unknown", and the reading is inverted in the quietest
    # possible way.
    #
    # Added here rather than left to a per-task grep because this table is the
    # project's canonical home for a source rule over these scan roots, and the
    # task that built the table not using it for its own new rule is the gap
    # this row closes. A grep in one task's testing plan protects that task; a
    # row protects every file written afterwards.
    {
        field   => 'state_metric_context',
        pattern => qr/\bmy\s*\(?\s*\@\w+\s*\)?\s*=\s*(?:CWF::TaskState::)?
                      state_(?:done|achievable)\s*\(/x,
        exempt  => sub { 0 },
        actual   => 'a list-context call to a state metric',
        expected => 'a scalar-context call',
        fix      => sub {
            "Assign state_done/state_achievable to a scalar in $_[0] — they answer undef when there is nothing to measure, and undef in list context is a one-element list containing undef, which is TRUE (see CWF::TaskState's contract under state_done)."
        },
    },

    # ROW 5 (Task 266) — one line model: `split /^/`, not `split /\n/`.
    #
    # `split /\n/` drops the terminator, so the reassembly has to invent one —
    # and the two halves drift. Measured instances: a CRLF source left a stray
    # \r that a `[ \t]*\z` fence closer could not match, so a validator blanked
    # every line from the opening fence to EOF; and a half-converted rejoin in
    # cwf-apply-artefacts DOUBLED every newline in a file it writes back to the
    # user's CLAUDE.md. `split /^/` is terminator-preserving and is the same
    # list `readline` produces, which is why there are two line producers in
    # this codebase rather than three.
    #
    # The rule is deliberately NOT a blanket ban — see %LINE_MODEL_EXEMPT for
    # the discriminator and the sites it exempts.
    {
        field   => 'line_model',
        pattern => qr/\bsplit\s*\(?\s*(?:m?\/|qr\/)\\n\//,
        exempt  => sub { $LINE_MODEL_EXEMPT{ $_[0] } },
        actual   => 'a split on a bare newline',
        expected => 'split /^/, or an entry in %LINE_MODEL_EXEMPT',
        fix      => sub {
            "Use `split /^/` in $_[0] — it preserves each line's terminator, so the reassembly is `join ''` and there is nothing to re-invent. If this split CLASSIFIES AND DISCARDS (command output, a token scan) it owes nothing to the file's line model: add it to %LINE_MODEL_EXEMPT in this file with its reason (see docs/conventions/perl.md)."
        },
    },

    # ROW 6 (Task 271) — enumerate with opendir/readdir, never with the csh glob.
    #
    # Perl's default glob is File::Glob::csh_glob, which applies csh WORD
    # SPLITTING to its pattern. So under a checkout path containing whitespace
    # ("/home/u/my repo/implementation-guide/*-*-*") every enumeration in
    # CWF::TaskPath returned the empty list, and every caller read that as "not
    # a CWF repo" — no error, no diagnostic, thirteen call sites. The defect is
    # a property of the FUNCTION, not of any one call, which is what makes it a
    # rule rather than thirteen fixes.
    #
    # THE PATTERN IS DELIBERATELY WIDER THAN `\bglob\s*\(`. That narrow form
    # matches the paren call and nothing else, missing `glob "$dir/*"`,
    # `glob $pat` and the single-quoted form — which are the most natural ways
    # to reintroduce the defect, and therefore precisely what the rule is for.
    #
    # `csh_glob` IS NAMED EXPLICITLY, and the reason is that the lookbehind alone
    # gets this wrong. `(?<!\w)` was written to exclude `bsd_glob`, which does not
    # word-split and is the sanctioned alternative — but it excludes `csh_glob`
    # by the same accident, and csh_glob is the word-splitting implementation
    # itself. `use File::Glob qw(csh_glob); csh_glob($pat)` would have
    # reintroduced the exact defect with the rule silent.
    #
    # RESIDUAL, stated rather than implied: the discriminating class decides on
    # the character AFTER the name, so `glob @list`, `glob join(...)` and
    # `glob lc $x` are not matched. Those forms are not how the defect gets
    # written back in, but the rule does not cover them and the prose must not
    # claim it does.
    #
    # THE MESSAGES BELOW MUST NOT CONTAIN A MATCHING CALL FORM. This file is
    # inside its own scan roots and this row has NO exemption set, so a message
    # written with the call form in it would make the file violate the rule it
    # defines. Row 1's comment records the same trap; this is the second time it
    # has been worth writing down.
    #
    # A preceding `-` is excluded as `\w` is: `--phase-glob'` is a flag name in a
    # string, never a call (Task 306).
    #
    # LIMITATION, stated rather than discovered: the rule cannot reliably match
    # the angle-bracket glob form, which is lexically ambiguous with readline
    # (`<$fh>`). None exists in the scan roots today. The Git -z rule already
    # carries a limitation of the same shape.
    {
        field   => 'glob_enumeration',
        pattern => qr/(?:(?<![\w-])glob|(?<!\w)csh_glob|File::Glob::csh_glob)\s*[("'\$]/,
        exempt  => sub { 0 },
        actual   => 'a csh-splitting glob call',
        expected => 'a CWF::TaskPath::walk_task_tree, ::enumerate_tasks, ::resolve_num or ::list_md_files call',
        fix      => sub {
            "Enumerate with opendir/readdir in $_[0] — Perl's default glob applies csh word splitting, so a checkout path containing whitespace fragments the pattern and the call silently returns nothing. Use CWF::TaskPath::walk_task_tree, ::enumerate_tasks, ::resolve_num or ::list_md_files for task trees. If this site genuinely needs pattern expansion, use File::Glob::bsd_glob with pinned flags and record the invariant at the call (see docs/conventions/perl.md)."
        },
    },

    # ROW 8 (Task 289.4) — the walker's primitives stay inside CWF::TaskPath.
    #
    # list_task_dirs and read_task_level are the pieces walk_task_tree is built
    # from. A caller that recurses with them by hand is a second walker, with
    # its own containment and its own unreadable policy: the shape Task 289
    # removed from every site. Exempt: TaskPath.pm, their owner, only. Refines
    # the parent design (D12), which named an allowlist of two more files;
    # neither calls either primitive, so there is no allowlist until a real
    # exception exists.
    #
    # Rows 1 and 6 record the trap this message avoids: it names no call form
    # of either primitive, because this file is in its own scan roots.
    #
    # RESIDUALS, stated rather than implied: a walker written with opendir,
    # File::Find, IO::Dir or a bsd_glob recursion is not call-shaped and is not
    # caught, nor is a primitive reached through a code reference or called
    # without parentheses.
    {
        field   => 'task_tree_listing',
        pattern => qr/\b(?:list_task_dirs|read_task_level)\s*\(/,
        exempt  => sub { $_[0] eq '.cwf/lib/CWF/TaskPath.pm' },
        actual   => 'a direct call to a task-tree walking primitive',
        expected => 'a CWF::TaskPath::walk_task_tree, ::enumerate_tasks, ::resolve_num or ::list_md_files call',
        fix      => sub {
            "Walk the task tree in $_[0] through CWF::TaskPath::walk_task_tree (or enumerate_tasks, resolve_num, list_md_files), not with the primitives it is built from: a hand-written recursion carries its own containment and unreadable-directory policy, which is how the sites Task 289 converted went wrong (see docs/conventions/perl.md)."
        },
    },

    # ROW 8b (Task 291) — CWF::TaskPath lists a directory in one place,
    # read_task_level. A second listing there is a second walker inside the
    # module, which row 8 cannot see. Applies to TaskPath.pm alone.
    #
    # RESIDUALS, stated rather than implied: a second listing written with
    # IO::Dir, File::Find or a glob, or an opendir reached through a code
    # reference, is not caught; review is the guard there.
    {
        field   => 'task_tree_second_listing',
        pattern => qr/\bopendir\b.*\bopendir\b/s,
        exempt  => sub { $_[0] ne '.cwf/lib/CWF/TaskPath.pm' },
        actual   => 'a second directory listing in CWF::TaskPath',
        expected => 'one listing, in read_task_level',
        fix      => sub {
            "List directories in $_[0] only through read_task_level: every enumerator in the module is built on it, so its absent-versus-unreadable and dot-skip rules hold everywhere (see docs/conventions/perl.md)."
        },
    },

    # PER-MATCH ROWS (Task 303.1.3). These carry `find` rather than `pattern`:
    # it reads the scanned text (see _mask_literals) and returns one
    # [offset, call text] pair per offending call, so each is reported with
    # its line. They cover every Perl file the walker visits, hooks included,
    # not only @SCAN_ROOTS.

    # ROW 9 — no process is spawned through a shell.
    #
    # A command string, a shell named as the program, a backtick or a qx is
    # parsed by /bin/sh, so a value containing whitespace splits into several
    # arguments and one containing a metacharacter or a quote runs. The list
    # form hands each argument to execvp whole. This replaces row 7, which
    # caught the git case alone (Task 272): the defect is the shell, not git.
    #
    # NO EXEMPTION SET, and CWF::IO is not exempt either: the module that runs
    # every child has the least reason of any file to reach a shell.
    {
        field    => 'no_shell_spawn',
        find     => \&_find_shell_spawns,
        exempt   => sub { 0 },
        expected => 'a list-form spawn naming its program',
        fix      => sub {
            "Spawn without a shell in $_[0]: pass the program as a plain literal first argument followed by its arguments, or use the block form with the program in a variable, or call CWF::IO's capture_cmd or run_quiet (Perl code under a time limit: call_in_child). A command string, a shell as the program, a backtick or a qx is parsed by /bin/sh, so any byte a value contributes can split an argument or run a command (see docs/conventions/perl.md)."
        },
    },

    # ROW 10 — file and process I/O goes through CWF::IO.
    #
    # CWF::IO is where bytes become text and back, and where a child's output
    # is captured with its status. A raw open, an Encode call or a JSON
    # encoder elsewhere is a second boundary with its own idea of the
    # encoding, which is how the review blocks came to be written in Latin-1.
    #
    # IO.pm is exempt whole, being the boundary. Every other raw call that has
    # to stay is in %IO_BYTES_EXEMPT, keyed on file, sub and the call itself.
    {
        field        => 'io_boundary',
        find         => \&_find_raw_io,
        exempt       => sub { $_[0] eq '.cwf/lib/CWF/IO.pm' },
        # Looked up when the row runs, as %GIT_Z_CALL_EXEMPT is, so a caller's
        # `local` on the table is seen.
        exempt_calls => sub { \%IO_BYTES_EXEMPT },
        expected     => 'a CWF::IO call',
        fix          => sub {
            "Do this I/O through CWF::IO in $_[0] (read_bytes, read_text, read_json, write_bytes, write_text, write_json, append_text, each_line, capture_cmd, run_quiet, call_in_child): it is the one place bytes are decoded and encoded, and a second boundary is a second idea of the encoding. If the raw call has to stay, add it to %IO_BYTES_EXEMPT in PerlConventions.pm with its reason (see docs/conventions/perl.md)."
        },
    },

    # NOT A ROW, deliberately, and the omission is reasoned rather than
    # forgotten:
    #
    #   - The state_done NUMERIC-USE route. Row 4 above catches the CONTEXT
    #     mistake, which is call-shaped. How a returned value is subsequently
    #     USED — compared, interpolated, added to — is not: a textual rule
    #     cannot see it, and a rule that fires on a shape gets trusted as
    #     coverage it does not have. state_done has five consumers and each is
    #     guarded explicitly; that is the protection, not a regex.
    #   - The COMPARISON-SCAN route — a consumer re-implementing the -f loop
    #     over an expected set. Not regex-detectable at all, and NOT closed:
    #     reaching the set through the owner does not stop a consumer testing
    #     presence itself.
    #
    #     This comment has now asserted closure twice and been wrong twice, so
    #     it asserts none. Pass 1 of Task 265 said the route was "closed by the
    #     set being reachable only through the owner" while
    #     context-inheritance-v2.1 ran exactly that loop. Pass 2 said "every
    #     consumer now takes presence from compare()" while
    #     security-review-changeset tested it at two sites — :835 (a bare -f on
    #     a layout-derived phase file) and :1116 (an lstat loop over
    #     phases_before's names, written that way deliberately).
    #
    #     What is actually true, and all that is: compare() is the only
    #     producer of `present`, so a consumer that wants presence WITHOUT
    #     re-deriving it has exactly one place to get it. Consumers that test
    #     it themselves still exist; the ones inside the phase-set completion
    #     and gating path do not, because a wrong answer there is a wrong
    #     status rather than a wider diff. Check the site, do not trust this
    #     paragraph to have counted them for you.
);

# Path-emitting git subcommands the convention applies to.
my $PATH_CMDS = qr/status|diff|ls-files|diff-tree|diff-index/;

# Where hook scripts live: Claude Code hooks, and the git hook parts CwF
# installs. Every Perl script under these must carry $HOOK_TRAP_LINE (Task
# 289.2, D3): a hook keeps its own exit code on a broken task tree, whatever it
# happens to reach today.
our @HOOK_ROOTS = ('.cwf/scripts/hooks', '.cwf/templates/install/githooks');
our $HOOK_TRAP_LINE = q[{ no warnings 'once'; $CWF::TaskPath::TRAP_BROKEN_TREE = 1 }];

# The one walk (Task 303.1.3). Every file under these is visited once; which
# checks run on it is decided by the path (see validate). Each scan and hook
# root sits inside one of these, so nothing is visited twice.
our @IO_ROOTS = ('.cwf/lib', '.cwf/scripts', '.cwf/templates/install/githooks');

for my $root (@SCAN_ROOTS, @HOOK_ROOTS) {
    die "PerlConventions: $root is under no \@IO_ROOTS entry\n"
        unless grep { _under($root, $_) } @IO_ROOTS;
}

sub _under {
    my ($rel, $root) = @_;
    return $rel eq $root || index($rel, "$root/") == 0;
}

sub validate {
    my ($git_root) = @_;
    # What every file's checks share; each file adds its own keys to a copy.
    my %run = (
        allow      => { map { $_ => 1 } @GRANDFATHERED },
        violations => [],
        seen       => {},
    );
    my %visited;
    _walk($git_root, $run{violations}, sub {
        my ($abs, $rel, $src) = @_;
        $visited{$rel} = 1;
        _check_file({ %run, abs => $abs, rel => $rel, src => $src });
    });
    _exemption_tally(\%run, \%visited);
    return @{ $run{violations} };
}

# Visit every file under @IO_ROOTS, calling $cb->($abs, $rel, $src).
#
# FAILS CLOSED (Task 289.5, widened to every root): what cannot be read is a
# violation, never "no files". A root that is absent is skipped, and so is a
# plain file there. A symlink, root or file, is a violation: File::Find would
# not descend into a linked directory, and a linked file is checked somewhere
# other than where it sits.
sub _walk {
    my ($git_root, $violations, $cb) = @_;
    my %reported;
    my $report = sub {
        my ($path, $why) = @_;
        my $rel = File::Spec->abs2rel($path, $git_root);
        push @$violations, _unreadable($rel, $why) unless $reported{$rel}++;
        return;
    };
    # File::Find warns and skips a directory it cannot open. That skip is a
    # violation here, and the warning is consumed so it is reported once;
    # every other warning goes on to whatever handler was there before.
    # Matched as the whole message, so a ") :" inside a name cannot move the
    # split; the reason is rendered through diag_path regardless.
    my $outer = $SIG{__WARN__};
    local $SIG{__WARN__} = sub {
        my ($msg) = @_;
        return $report->($1, $2)
            if $msg =~ /\ACan't opendir\((.*)\): ([^\n]*)\n(?: at .* line \d+\.\n)?\z/s;
        ref $outer eq 'CODE' ? $outer->($msg) : warn $msg;
    };
    for my $root (@IO_ROOTS) {
        my $abs = "$git_root/$root";
        unless (lstat $abs) {
            $report->($abs, "$!") unless $!{ENOENT};
            next;
        }
        if (-l _) { $report->($abs, 'is a symlink'); next }
        next unless -d _;
        File::Find::find({
            no_chdir => 1,
            wanted   => sub {
                my $path = $File::Find::name;
                return $report->($path, "$!") unless lstat $path;
                return $report->($path, 'is a symlink') if -l _;
                if (-d _) {
                    $report->($path, 'not readable and searchable') unless -r _ && -x _;
                    return;
                }
                return unless -f _;
                my ($src, undef, undef, $detail) = read_bytes($path);
                return $report->($path, $detail) unless defined $src;
                $cb->($path, File::Spec->abs2rel($path, $git_root), $src);
            },
        }, $abs);
    }
    return;
}

sub _unreadable {
    my ($rel, $why) = @_;
    my $shown = CWF::TaskPath::diag_path($rel);
    return _violation($shown, 'unreadable', 'unreadable (' . CWF::TaskPath::diag_path($why) . ')',
        'a readable file or directory',
        "Fix the permissions of $shown, or replace the symlink with the file: what cannot be "
      . 'read cannot be checked, so it is reported rather than passed.');
}

# Perl is a script (a perl shebang) or a module (a `package` line, any
# namespace). t/test-suite-io.t asks the same question of every file in t/.
sub _is_script { return $_[0] =~ m{\A\#!\S*/(?:env[ \t]+)?perl\b} }
sub _is_perl   { return _is_script($_[0]) || $_[0] =~ /^package\s+[\w:]+/m }

# One file's checks. $f carries the run's shared keys (allow, violations,
# seen) and the file's own: abs, rel, src, then first_line, is_script and the
# scanned text m, set here. A file that is not Perl (_is_perl) is not checked.
sub _check_file {
    my ($f) = @_;
    ($f->{first_line}) = $f->{src} =~ /\A([^\n]*)/;
    $f->{first_line} //= '';
    $f->{is_script} = _is_script($f->{src});
    return unless _is_perl($f->{src});
    $f->{m} = _mask_literals($f->{src});

    _check_conventions($f) if grep { _under($f->{rel}, $_) } @SCAN_ROOTS;
    if ($f->{is_script}) {
        _check_hook_trap($f) if grep { _under($f->{rel}, $_) } @HOOK_ROOTS;
        _check_init_script($f);
    }
    _check_calls($f);
    return;
}

# A required-presence rule, not a @SOURCE_RULES row (those flag a forbidden
# pattern). Read from the comment-blanked text, where POD, comments and
# anything after __END__ or __DATA__ are spaces; a match counts at column 0,
# outside any literal (whose contents the scanned text blanks) and any named
# sub. A block that never runs (`if (0) {`) is not detected.
sub _check_hook_trap {
    my ($f) = @_;
    my $m = $f->{m};
    my @at;
    push @at, $-[0] while $m->{nc} =~ /^\Q$HOOK_TRAP_LINE\E[ \t]*$/mg;
    my $first = substr $HOOK_TRAP_LINE, 0, 1;    # blanked in the scanned text inside a literal
    return if grep { substr($m->{scan}, $_, 1) eq $first && _sub_at($m, $_) eq '' } @at;
    my $shown = CWF::TaskPath::diag_path($f->{rel});
    push @{ $f->{violations} }, _violation(
        $shown, 'hook_trap',
        '(missing)', $HOOK_TRAP_LINE,
        "Add the line \"$HOOK_TRAP_LINE\" after the use lines of $shown — every hook sets "
      . 'the broken-task-tree trap, so a broken tree cannot change its exit code '
      . '(see docs/conventions/perl.md and CWF::TaskPath::broken_tree).',
    );
    return;
}

# Every Perl script calls CWF::IO::init_script, which puts UTF-8 layers on
# STDOUT and STDERR and keeps STDIN and @ARGV as bytes for CWF::IO to decode.
# Nothing else does since CwF stopped setting PERL5OPT, and a session that
# still sets it hides a missing call: the script passes here and garbles
# non-ASCII on a fresh install.
sub _check_init_script {
    my ($f) = @_;
    return if $f->{m}{scan} =~ /\binit_script\s*\(/;
    push @{ $f->{violations} }, _violation(
        $f->{rel}, 'init_script',
        '(missing)', 'a CWF::IO::init_script() call',
        "Call CWF::IO::init_script() in $f->{rel} before any I/O: it sets the UTF-8 layers "
      . 'on STDOUT and STDERR and keeps STDIN and @ARGV as bytes, and nothing else does '
      . '(see docs/conventions/perl.md).',
    );
    return;
}

# The rules that predate the walk, over @SCAN_ROOTS only.
sub _check_conventions {
    my ($f) = @_;
    my ($rel, $src, $violations) = @$f{qw(rel src violations)};

    my $code = _strip_pod_and_comments($src);

    # Preamble: 'use strict' and 'use warnings'. Checked because the utf8
    # remediation below tells the author to add the pragma "after 'use strict;
    # use warnings;'" — a rule that presupposed a preamble nothing inspected.
    # It matters most for a file vendored from outside the repo, where house
    # preamble discipline is an assumption rather than an inheritance.
    for my $pragma (qw(strict warnings)) {
        next if $src =~ /^use\s+$pragma\s*;/m;
        push @$violations, _violation(
            $rel, "use_$pragma",
            '(missing)', "use $pragma;",
            "Add 'use $pragma;' to $rel — every CWF Perl file compiles under both.",
        );
    }

    # Source-pragma: every Perl file must declare 'use utf8;', regardless of
    # whether non-ASCII bytes are currently present. Default-on prevents the
    # latent failure where a future literal silently double-encodes.
    if ($src !~ /^use\s+utf8\s*;/m) {
        push @$violations, _violation(
            $rel, 'use_utf8',
            '(missing)', 'use utf8;',
            "Add 'use utf8;' after 'use strict; use warnings;' in $rel — every CWF Perl file declares the source pragma unconditionally so a future non-ASCII literal is read as the characters it shows, not as their UTF-8 bytes.",
        );
    }

    # The pattern rows (see @SOURCE_RULES). One table, walked once, so
    # adding a fourth route to the same defect is a row rather than a fourth
    # bespoke `if` written in whatever shape its author reached for.
    for my $rule (@SOURCE_RULES) {
        next unless $rule->{pattern};
        next if $rule->{exempt}->($rel);
        next unless $code =~ $rule->{pattern};
        push @$violations, _violation(
            $rel, $rule->{field}, $rule->{actual}, $rule->{expected},
            $rule->{fix}->($rel),
        );
    }

    # POD well-formedness. Carried as a standing check here rather than as a
    # one-off command in a task's validation step, which is what makes it a
    # gate instead of a moment: Test::Pod is not installed and this project is
    # core-modules-only, so the obvious tool is the one the constraint forbids.
    # Pod::Checker is core.
    #
    # num_errors() returns -1 for a file with NO POD, which is not a failure —
    # most files here have none. Only a positive count is a violation.
    {
        my $report = '';
        if (open my $sink, '>', \$report) {
            my $checker = Pod::Checker->new(-warnings => 0);
            eval { $checker->parse_from_file($f->{abs}, $sink); 1 };
            close $sink;
            my $errs = $checker->num_errors;
            if (defined $errs && $errs > 0) {
                $report =~ s/\s+\z//;
                push @$violations, _violation(
                    $rel, 'pod_wellformed',
                    "$errs podchecker error(s)", 'POD that podchecker accepts',
                    "Fix the POD in $rel — podchecker reports: $report",
                );
            }
        }
    }

    return unless $f->{is_script};

    # Shebang: every Perl script in scan roots uses '#!/usr/bin/env perl'.
    # Flags on the kernel shebang line are split differently across kernels,
    # and a -C there is "too late" once the interpreter has started (Task 137).
    if ($f->{first_line} !~ m{\A\#!/usr/bin/env perl\s*\z}) {
        push @$violations, _violation(
            $rel, 'shebang',
            $f->{first_line}, '#!/usr/bin/env perl',
            "Change shebang to '#!/usr/bin/env perl' in $rel — kernel-line flags are split differently across kernels. Decoding of the standard streams and \@ARGV is CWF::IO::init_script's job (see docs/conventions/perl.md).",
        );
    }

    return if $f->{allow}{$rel};

    # Git output-capture: scripts only. Grandfathered files bypass this rule.
    for my $cap (_find_git_captures($code)) {
        next if _has_z($cap);
        next if _call_exempt($f, name => 'git_z', table => \%GIT_Z_CALL_EXEMPT, text => $cap);
        push @$violations, _violation(
            $rel, 'git_z',
            _summarise($cap), 'invocation including -z',
            "Add '-z' to the git invocation in $rel; path-emitting git subcommands must be NUL-separated (see docs/conventions/git-path-output.md).",
        );
    }
    return;
}

# The per-match rows (`find`), on the scanned text. A file the scanner cannot
# read is one `unparsed` violation and nothing else: its other hits would be
# read from a text that is wrong somewhere. Its exemptions are then not
# tallied, since nothing was matched against them.
sub _check_calls {
    my ($f) = @_;
    my ($rel, $m, $violations) = @$f{qw(rel m violations)};
    if (my ($u) = @{ $m->{unparsed} }) {
        push @$violations, _unparsed_violation($rel, $m, @$u);
        $f->{seen}{unparsed}{$rel} = 1;
        return;
    }
    for my $rule (grep { $_->{find} } @SOURCE_RULES) {
        next if $rule->{exempt}->($rel);
        my $table = $rule->{exempt_calls} && $rule->{exempt_calls}->();
        for my $hit ($rule->{find}->($m)) {
            my ($off, $text) = @$hit;
            # Both rows can meet the same unending call; it is reported once.
            unless (defined $text) {
                push @$violations, _unparsed_violation($rel, $m, $off, 'a call that does not end');
                $f->{seen}{unparsed}{$rel} = 1;
                return;
            }
            next if $table && _call_exempt($f, name => $rule->{field}, table => $table,
                                           text => $text, sub => _sub_at($m, $off));
            push @$violations, _violation(
                $rel, $rule->{field}, 'line ' . _line_of($m, $off) . ': ' . _summarise($text),
                $rule->{expected}, $rule->{fix}->($rel),
            );
        }
    }
    return;
}

sub _unparsed_violation {
    my ($rel, $m, $off, $why) = @_;
    return _violation($rel, 'unparsed', 'line ' . _line_of($m, $off) . ": $why",
        'source the scanner reads',
        "The I/O and shell checks could not read $rel from line " . _line_of($m, $off)
      . ', so they did not pass it. Teach the scanner in PerlConventions.pm (_mask_literals) '
      . 'this form, or write the code in a form it reads; never exempt it.');
}

sub _line_of {
    my ($m, $off) = @_;
    return 1 + (substr($m->{src}, 0, $off) =~ tr/\n//);
}

# ---------------------------------------------------------------------------
# Call exemptions (see %GIT_Z_CALL_EXEMPT).
# ---------------------------------------------------------------------------

# True when call text `text`, inside sub `sub` of file $f, is exempted by an
# entry of table `table`, named `name`. Counts the match, for _exemption_tally.
sub _call_exempt {
    my ($f, %a) = @_;
    my $entries = $a{table}{ $f->{rel} } or return 0;
    for my $i (0 .. $#$entries) {
        my $e = $entries->[$i];
        next if defined $e->{sub} && $e->{sub} ne ($a{sub} // '');
        next unless $a{text} =~ $e->{call};
        $f->{seen}{ $a{name} }{ $f->{rel} }[$i]++;
        return 1;
    }
    return 0;
}

# After the walk, once, for every entry of both tables: it exempted exactly
# its count. Counted here rather than per file, so an entry whose file was
# walked but not checked (no longer Perl, grandfathered, moved to another
# root) is reported too, not left waiting to exempt a call nobody reviewed.
sub _exemption_tally {
    my ($run, $visited) = @_;
    for my $t (['git_z', \%GIT_Z_CALL_EXEMPT], ['io_boundary', \%IO_BYTES_EXEMPT]) {
        my ($name, $table) = @$t;
        for my $rel (sort keys %$table) {
            unless ($visited->{$rel}) {
                push @{ $run->{violations} }, _violation($rel, 'exemption_unused',
                    "a $name exemption for a file the walk did not reach", 'a scanned file',
                    "Remove the $name entries for $rel from PerlConventions.pm: the file is not "
                  . 'under the scanned roots, so the entries exempt nothing.');
                next;
            }
            # An unparsed file's calls were never matched (see _check_calls).
            next if $name eq 'io_boundary' && $run->{seen}{unparsed}{$rel};
            my $entries = $table->{$rel};
            for my $i (0 .. $#$entries) {
                my $want = $entries->[$i]{count} // 1;
                my $got  = $run->{seen}{$name}{$rel}[$i] // 0;
                next if $got == $want;
                my $over = $got > $want;
                push @{ $run->{violations} }, _violation(
                    $rel, $over ? 'exemption_ambiguous' : 'exemption_unused',
                    "$name exemption " . ($i + 1) . " matched $got call(s)", "$want call(s)",
                    $over
                      ? "Narrow $name exemption " . ($i + 1) . " for $rel in PerlConventions.pm, or raise its count: it matches more calls than it was written for, so a new call is exempted without review."
                      : "Remove or fix $name exemption " . ($i + 1) . " for $rel in PerlConventions.pm: it matches fewer calls than its count, so it is stale.",
                );
            }
        }
    }
    return;
}

# ---------------------------------------------------------------------------
# The scanned text (Task 303.1.3). The per-match rows read a copy of the
# source in which every comment, POD block and data section, and the CONTENTS
# of every literal that does not run, are spaces. Length and newlines are kept,
# so an offset there is the same offset in the source. A word in a string or a
# message is not a call. A backtick or qx command, an `s///e` replacement, and
# code interpolated through @{[ ]} or ${\ } run, so they stay.
#
# A second copy blanks comments only. A rule finds a call in the first and
# reads its arguments from the second, so it can judge a literal's text, and a
# comment inside the arguments cannot pose as one.
#
# This lexes the Perl this repo writes, not all Perl. What it cannot read is
# `unparsed` and FAILS CLOSED (owner, 2026-10-16): a literal open at the end of
# the file, unbalanced brackets, a heredoc form it does not handle, a code
# block in a pattern, a format. The fix is here, never an exemption.
# ---------------------------------------------------------------------------

# One _mask_literals run. The lexer recurses into interpolated code, and every
# level reads the one source and writes the same two copies.
my ($M_src, $M_scan, $M_nc, @M_unparsed, @M_spawns, %M_heredoc_jump);

my %QUOTE_OP = map { $_ => 1 } qw(q qq qw qx m qr s tr y);

# Words after which a `/` starts a pattern rather than dividing: keywords and
# named operators that take an operand, and the standard filehandles, which a
# heredoc follows in `print STDERR <<EOT`. Any other word is read as a term.
my %OPERAND_WORD = map { $_ => 1 } qw(
    and or not xor x lt gt le ge eq ne cmp if elsif unless while until for
    foreach return split grep map join push unshift print printf say die warn
    defined ref scalar lc uc lcfirst ucfirst length sort reverse keys values
    each exists delete when do eval local my our croak confess
    STDIN STDOUT STDERR
);

# Words whose parenthesised condition is followed by a block, not a subscript.
my %CONTROL_WORD = map { $_ => 1 } qw(if elsif unless while until for foreach);

# Words a block follows directly.
my %BLOCK_WORD = map { $_ => 1 } qw(else BEGIN END INIT CHECK UNITCHECK);

my %CLOSER = ('(' => ')', '[' => ']', '{' => '}', '<' => '>');

# How far the call readers look either side of a word.
my $NEAR_CHARS = 64;

sub _mask_literals {
    my ($src) = @_;
    ($M_src, $M_scan, $M_nc) = ($src, $src, $src);
    @M_unparsed = @M_spawns = ();
    %M_heredoc_jump = ();
    pos($M_src) = 0;
    _mask_code(length $M_src);
    _unparsed((sort { $a <=> $b } keys %M_heredoc_jump)[0], 'a heredoc body the scanner did not reach')
        if %M_heredoc_jump && !@M_unparsed;
    return {
        src => $M_src, scan => $M_scan, nc => $M_nc,
        unparsed => [@M_unparsed], spawns => [@M_spawns],
    };
}

# Records the first reason the file cannot be read and ends the lex.
sub _unparsed {
    my ($off, $why) = @_;
    push @M_unparsed, [$off, $why] unless @M_unparsed;
    pos($M_src) = length $M_src;
    return;
}

# Spaces over [$from, $to), newlines kept; in the comment copy too if $comment.
sub _blank {
    my ($from, $to, $comment) = @_;
    return if $to <= $from;
    (substr $M_scan, $from, $to - $from) =~ tr/\n/ /c;
    (substr $M_nc, $from, $to - $from) =~ tr/\n/ /c if $comment;
    return;
}

sub _peek {
    my ($re) = @_;
    return substr($M_src, pos $M_src, 256) =~ $re;
}

# Space and comments between two tokens.
my $GAP = qr/(?>(?:\s+|#[^\n]*)*)/;

# True when $re matches at pos($M_src), read as far as it takes: unlike
# _peek's window, it cannot end inside a long comment. pos is kept.
sub _ahead {
    my ($re) = @_;
    my $at = pos $M_src;
    my $hit = $M_src =~ /\G$re/gc;
    pos($M_src) = $at;
    return $hit;
}

sub _at_line_start {
    my ($p) = @_;
    return $p == 0 || substr($M_src, $p - 1, 1) eq "\n";
}

# Lex code from pos($M_src) up to $limit. $prev is what the last token was:
# a term (so `/` divides and `{` subscripts), an operator or statement start
# (so `/` starts a pattern), an arrow or sigil (so the next word is a name,
# never a quote operator), `sub` (the next word is a name and a block follows),
# or a block head (else, BEGIN, `sub NAME`, a control word's closed condition),
# after which `{` opens a block that closes to a statement start.
sub _mask_code {
    my ($limit) = @_;
    my @open;    # [bracket, offset, what it closes to]
    my $prev = 'stmt';
    my $awaits_condition = 0;    # a control word is waiting for its condition's `(`
    my $awaits_value_block = 0;    # `do` or `eval` is waiting for its block's `{`
    while (!@M_unparsed && (my $p = pos $M_src) < $limit) {
        if (_at_line_start($p) && $M_src =~ /\G=[A-Za-z]/gc) {
            my $end = $M_src =~ /\G.*?^=cut\b[^\n]*(?:\n|\z)/gcms ? pos $M_src : length $M_src;
            _blank($p, $end, 1);
            pos($M_src) = $end;
            next;
        }
        if ($M_src =~ /\G\n/gc) {
            my $jump = delete $M_heredoc_jump{ pos $M_src };
            pos($M_src) = $jump if defined $jump;
            next;
        }
        next if $M_src =~ /\G[ \t\r\f]+/gc;
        if ($M_src =~ /\G#[^\n]*/gc) { _blank($p, pos $M_src, 1); next }

        my $c = substr $M_src, $p, 1;

        # Variables. `$` and `@` always start one; `%`, `&` and `*` do only
        # where a term cannot stand, being operators after one. `$` with one
        # punctuation character ($/, $', $", $#, $;) is one token, so its
        # second character never opens a comment or a literal.
        if ($c eq '$' || $c eq '@' || ($prev ne 'term' && $c =~ /[%&*]/)) {
            if ($M_src =~ /\G(?:\$\#|[\$\@%&*])\$*(?:::)?[A-Za-z_]\w*(?:::\w+)*/gc
                || $M_src =~ /\G\$\#?\^\w/gc || $M_src =~ /\G\$\{\^\w+\}/gc
                || $M_src =~ /\G[\$\@]\d+/gc) {
                $prev = 'term';
                next;
            }
            if ($M_src =~ /\G(?:\$\#|[\$\@%&*])\$*(?=\{)/gc) { $prev = 'sigil'; next }
            # Not `$)` or `$]`: in a prototype, `($)` closes the bracket.
            if ($M_src =~ /\G(?:\$[^\w\s\{)\]}]|[\@%][-+!])/gc) { $prev = 'term'; next }
        }

        if ($M_src =~ /\G(?:0[xXbB][0-9a-fA-F_]+|\d[\d_]*(?:\.(?!\.)[\d_]*)?(?:[eE][-+]?\d+)?)/gc) {
            $prev = 'term';
            next;
        }

        if ($M_src =~ /\G((?:::)?[A-Za-z_]\w*(?:::\w+)*(?:::)?)/gc) {
            my $w = $1;
            if ($prev eq 'sub') { $prev = 'head'; next }
            if ($prev eq 'arrow' || $prev eq 'sigil' || _peek(qr/\A\s*=>/)) {
                $prev = 'term';
                next;
            }
            # Perl stops reading at either token, indented or not.
            if ($w eq '__END__' || $w eq '__DATA__') {
                _blank($p, length $M_src, 1);
                pos($M_src) = length $M_src;
                next;
            }
            return _unparsed($p, 'a format')
                if $w eq 'format' && $prev eq 'stmt' && _peek(qr/\A\s*\w*\s*=(?![=>~])/);
            # A quote word not after a sigil or arrow, nor before `=>`, is a quote
            # operator to Perl whatever the delimiter: `qx=id=`, `qx,id,` and,
            # after whitespace, `qx XidX` run. After whitespace, `#` starts a
            # comment and the delimiter follows it, which the scanner does not
            # read.
            if ($QUOTE_OP{$w}) {
                my $after = pos $M_src;
                my ($ws, $d) = $M_src =~ /\G(\s*)(\S)/gc ? ($1, $2) : ();
                pos($M_src) = $after;
                if (defined $d && ($d !~ /\w/ || length $ws)) {
                    return _unparsed($p, 'a quote operator with a comment before its delimiter')
                        if $d eq '#' && length $ws;
                    _quote_op($w, $p);
                    $prev = 'term';
                    next;
                }
            }
            # Only when its `(` follows; whether that bracket is a condition
            # (a block follows it) or a modifier's expression (`if ($n) / 2`)
            # is decided at its `)`.
            $awaits_condition = 1 if $CONTROL_WORD{$w}
                                  && _ahead(qr/$GAP(?:(?:my|our|state)\b$GAP)?(?:\$\w+$GAP)?\(/);
            $awaits_value_block = ($w eq 'do' || $w eq 'eval') && _ahead(qr/$GAP\{/);
            $prev = $w eq 'sub'       ? 'sub'
                  : $BLOCK_WORD{$w}   ? 'head'
                  : $OPERAND_WORD{$w} ? 'op'
                  :                     'term';
            next;
        }

        if ($c eq "'" || $c eq '"' || $c eq '`') {
            pos($M_src) = $p + 1;
            my ($s, $e) = _delimited($c) or return;
            _apply_mode($c eq "'" ? 'blank' : $c eq '"' ? 'interp' : 'raw', $s, $e);
            push @M_spawns, $p if $c eq '`';
            $prev = 'term';
            next;
        }

        if ($c eq '/') {
            if ($prev eq 'term') { $M_src =~ /\G\/\/?=?/gc; $prev = 'op'; next }
            pos($M_src) = $p + 1;
            my ($s, $e) = _delimited('/') or return;
            $M_src =~ /\G[A-Za-z]*/gc;
            _apply_mode('pattern', $s, $e) or return;
            $prev = 'term';
            next;
        }

        if ($c eq '<') {
            # An indented heredoc, after a term too (`print $fh <<~EOT`).
            return _unparsed($p, 'a heredoc form the scanner does not read')
                if $M_src =~ /\G<<~(?:\s*["'`]|[A-Za-z_])/gc;
            if ($M_src =~ /\G<<(?:"(\w+)"|'(\w+)'|`(\w+)`|([A-Za-z_]\w*))/gc) {
                my ($id, $mode) = defined $1 ? ($1, 'interp') : defined $2 ? ($2, 'blank')
                                : defined $3 ? ($3, 'raw') : ($4, 'interp');
                # After a term a bare `<<WORD` is a shift, unless a WORD line
                # follows: then it may be a heredoc after a user sub or a
                # bareword handle, and the scanner cannot tell which. A quoted
                # one is a heredoc wherever it stands.
                if ($prev eq 'term' && defined $4) {
                    my $eol = index $M_src, "\n", $p;
                    return _unparsed($p, 'a << the scanner cannot tell from a heredoc')
                        if $eol >= 0 && substr($M_src, $eol + 1) =~ /^\Q$id\E$/m;
                    pos($M_src) = $p + 2;
                    $prev = 'op';
                    next;
                }
                _heredoc($p, $id, $mode);
                $prev = 'term';
                next;
            }
            if ($prev ne 'term') {
                return _unparsed($p, 'a heredoc form the scanner does not read')
                    if $M_src =~ /\G<<\s+["'`]/gc;
                if ($M_src =~ /\G<\$?\w*>/gc) { $prev = 'term'; next }
            }
        }

        # A file test (-s $f, -e _) takes an operand; its letter is no word.
        if ($c eq '-' && $prev ne 'term' && $M_src =~ /\G-[A-Za-z](?![\w=])/gc) {
            $prev = 'op';
            next;
        }
        if ($M_src =~ /\G->/gc) { $prev = 'arrow'; next }

        if ($c eq '(' || $c eq '[' || $c eq '{') {
            pos($M_src) = $p + 1;
            my $subscript = $prev eq 'term' || $prev eq 'arrow' || $prev eq 'sigil';
            # $h{word}: a bareword key, whatever the word.
            if ($c eq '{' && $subscript && $M_src =~ /\G\s*-?[A-Za-z_]\w*\s*\}/gc) {
                $prev = 'term';
                next;
            }
            # A `do` or `eval` block is a value: `do { ... } / $n` divides.
            my $closes_to = $c eq '(' && $awaits_condition  ? 'head'
                          : $c ne '{' || $subscript         ? 'term'
                          : $awaits_value_block             ? 'term'
                          :                                   'stmt';
            ($awaits_condition, $awaits_value_block) = (0, 0);
            push @open, [$c, $p, $closes_to];
            $prev = $c eq '{' ? 'stmt' : 'op';
            next;
        }
        if ($c eq ')' || $c eq ']' || $c eq '}') {
            my $o = pop @open;
            return _unparsed($p, 'a closing bracket with no opener') unless $o;
            return _unparsed($o->[1], 'mismatched brackets') unless $CLOSER{ $o->[0] } eq $c;
            pos($M_src) = $p + 1;
            $prev = $o->[2];
            # A control word's bracket is a condition only when its block
            # follows, past any space or comment; before a `(` it was the
            # variable list of `for my ($k, $v) (%h)`, and that `(` is the
            # condition.
            if ($prev eq 'head' && $c eq ')') {
                if (_ahead(qr/$GAP\(/)) {
                    ($awaits_condition, $prev) = (1, 'op');
                } elsif (!_ahead(qr/$GAP\{/)) {
                    $prev = 'term';
                }
            }
            next;
        }

        pos($M_src) = $p + 1;
        $awaits_condition = 0 if $c eq ';';
        $prev = $c eq ';' ? 'stmt' : 'op';
    }
    return _unparsed($open[-1][1], 'an unclosed bracket') if @open && !@M_unparsed;
    return 1;
}

# The literal after a quote operator word at $p; pos is just past the word.
sub _quote_op {
    my ($w, $p) = @_;
    $M_src =~ /\G\s*/gc;
    my $open = substr $M_src, pos $M_src, 1;
    return _unparsed($p, 'a quote operator at the end of the file') if $open eq '';
    pos($M_src) = pos($M_src) + 1;
    my ($s1, $e1) = _delimited($open) or return;
    my ($s2, $e2, $open2);
    if ($w eq 's' || $w eq 'tr' || $w eq 'y') {
        $open2 = $open;
        if ($CLOSER{$open}) {
            $M_src =~ /\G\s*/gc;
            $open2 = substr $M_src, pos $M_src, 1;
            pos($M_src) = pos($M_src) + 1;
        }
        ($s2, $e2) = _delimited($open2) or return;
    }
    my $flags = '';
    ($flags) = $M_src =~ /\G([A-Za-z]*)/gc if $w =~ /\A(?:m|qr|s|tr|y)\z/;
    my $plain = $open eq "'";
    if    ($w eq 'q' || $w eq 'qw') { _apply_mode('blank', $s1, $e1) }
    elsif ($w eq 'qq')              { _apply_mode($plain ? 'blank' : 'interp', $s1, $e1) }
    elsif ($w eq 'qx')              { push @M_spawns, $p }
    elsif ($w eq 'tr' || $w eq 'y') { _apply_mode('blank', $s1, $e1); _apply_mode('blank', $s2, $e2) }
    else {
        _apply_mode($plain ? 'blank' : 'pattern', $s1, $e1) or return;
        _apply_mode($flags =~ /e/ ? 'code' : ($open2 eq "'") ? 'blank' : 'interp', $s2, $e2)
            if $w eq 's';
    }
    return;
}

# The body of a literal whose opening delimiter pos($M_src) has just passed:
# (body start, body end), pos left past the closer. A bracketing delimiter
# nests; a backslash escapes the next character.
sub _delimited {
    my ($open) = @_;
    my $close = $CLOSER{$open} // $open;
    my $start = pos $M_src;
    my $plain = $open eq $close ? qr/\G(?:[^\\\Q$close\E]+|\\.)*/s
                                : qr/\G(?:[^\\\Q$open$close\E]+|\\.)*/s;
    my $depth = 0;
    while (1) {
        $M_src =~ /$plain/gc;
        my $at = pos($M_src) // $start;
        return _unparsed($start - 1, 'a literal still open at the end of the file')
            if $at >= length $M_src;
        my $ch = substr $M_src, $at, 1;
        return _unparsed($start - 1, 'a literal still open at the end of the file') if $ch eq '\\';
        pos($M_src) = $at + 1;
        if ($ch eq $close) {
            return ($start, $at) unless $depth;
            $depth--;
        } else {
            $depth++;
        }
    }
}

# Blank, keep or lex a literal body according to how Perl reads it.
sub _apply_mode {
    my ($mode, $from, $to) = @_;
    if ($mode eq 'pattern') {
        return _unparsed($from, 'a code block inside a pattern')
            if substr($M_src, $from, $to - $from) =~ /\(\?\??\{/;
        $mode = 'interp';
    }
    if    ($mode eq 'blank')  { _blank($from, $to) }
    elsif ($mode eq 'interp') { _mask_interp($from, $to) }
    elsif ($mode eq 'code')   { _mask_island($from, $to) }
    return !@M_unparsed;
}

# An interpolating body: blanked, except @{[ ... ]} and ${\ ... }, which run.
sub _mask_interp {
    my ($from, $to) = @_;
    my $text = substr $M_src, $from, $to - $from;
    my $seg = $from;
    # After an even run of backslashes, which escape each other: in "\\@{[ ]}"
    # the block still runs.
    while (!@M_unparsed && $text =~ /(?<!\\)(?:\\\\)*\K(\@\{\[|\$\{(?=\\))/g) {
        my $code = $from + $+[0];
        my $close = $1 eq '@{[' ? ']' : '}';
        my $end = _island_end($code, $to, $close);
        return _unparsed($code, 'interpolated code the scanner cannot bound')
            if !defined $end || ($close eq ']' && substr($M_src, $end + 1, 1) ne '}');
        _blank($seg, $code);
        _mask_island($code, $end);
        $seg = $end;
        pos($text) = $end - $from;
    }
    _blank($seg, $to);
    return;
}

# Where interpolated code starting at $from ends: the $close that brings the
# bracket depth below zero.
sub _island_end {
    my ($from, $to, $close) = @_;
    my $at = _closer(\$M_src, $from, $to);
    return defined $at && substr($M_src, $at, 1) eq $close ? $at : undef;
}

# The offset of the closer, of any kind, that brings the bracket depth below
# zero in $$text between $from and $to; undef if there is none.
sub _closer {
    my ($text, $from, $to) = @_;
    my $depth = 0;
    for (my $i = $from; $i < $to; $i++) {
        my $ch = substr $$text, $i, 1;
        if ($ch =~ /[(\[{]/) { $depth++ }
        elsif ($ch =~ /[)\]}]/) { return $i unless $depth--; }
    }
    return;
}

# Lex [$from, $to) as code, then carry on where the caller was.
sub _mask_island {
    my ($from, $to) = @_;
    my $resume = pos $M_src;
    pos($M_src) = $from;
    _mask_code($to);
    pos($M_src) = $resume unless @M_unparsed;
    return;
}

# A heredoc whose operator is at $p: its body is the lines after this one, up
# to the terminator. The lexer jumps over it at this line's newline.
sub _heredoc {
    my ($p, $id, $mode) = @_;
    my $eol = index $M_src, "\n", pos $M_src;
    return _unparsed($p, 'a heredoc with no body') if $eol < 0;
    my $body = $eol + 1;
    return _unparsed($p, 'two heredocs on one line') if exists $M_heredoc_jump{$body};
    return _unparsed($p, 'a heredoc with no terminator')
        unless substr($M_src, $body) =~ /^\Q$id\E(?:\n|\z)/m;
    my ($end, $after) = ($body + $-[0], $body + $+[0]);
    _apply_mode($mode, $body, $end);
    push @M_spawns, $p if $mode eq 'raw';
    $M_heredoc_jump{$body} = $after;
    return;
}

# ---------------------------------------------------------------------------
# Reading calls out of the scanned text.
# ---------------------------------------------------------------------------

# Up to $n characters of $$text before $off.
sub _before {
    my ($text, $off, $n) = @_;
    my $from = $off > $n ? $off - $n : 0;
    return substr $$text, $from, $off - $from;
}

# True when the word at $off is a call or a keyword, not a name: not after a
# sigil, `->` or `sub`, not a bareword before `=>`, not a `{word}` subscript.
# A sigil may carry a package qualifier. After `&`, `*` or `%`, a name followed
# by `(` is a call: `&name(...)`, or an operator such as `2*name(...)`. After `$`
# or `@` it never is: `for my $pipe (@p)`.
sub _is_call_word {
    my ($scan, $off, $len) = @_;
    my $before = _before(\$scan, $off, $NEAR_CHARS);
    my $after  = substr $scan, $off + $len, $NEAR_CHARS;
    return 0 if $before =~ /[\$\@](?:\w+::)*\z/;
    return 0 if $before =~ /[%&*](?:\w+::)*\z/ && $after !~ /\A\s*\(/;
    return 0 if $before =~ /(?:->\s*|\bsub\s+)\z/;
    return 0 if $after =~ /\A\s*=>/;
    return 0 if $before =~ /\{\s*\z/ && $after =~ /\A\s*\}/;
    return 1;
}

# Where the call whose name ends at $at ends, in the scanned text. With a
# parenthesised argument list, after its `)`. Otherwise at the first `;`, or
# low-precedence `or`/`and`/statement modifier, at depth 0, or at the closer
# that takes the depth below 0. undef if the text runs out first.
sub _call_end {
    my ($m, $at) = @_;
    my $paren = substr($m->{scan}, $at, $NEAR_CHARS) =~ /\A\s*\(/;
    my $depth = 0;
    pos($m->{scan}) = $at;
    while ($m->{scan} =~ m{ \G (?:
              [^;()\[\]{}a-z]+                        # nothing that ends a call
            | (?<![\w\$\@%&:>])                       # a word, not a name or variable
              (?<low>or|and|xor|if|unless|until|while|for|foreach) \b
            | [a-z]\w*                                # any other word
            | (?<bracket>[;()\[\]{}])
          ) }xgc) {
        if (defined $+{low}) {
            return $-[0] if !$depth && !$paren;
            next;
        }
        next unless defined $+{bracket};
        my ($ch, $here) = ($+{bracket}, $-[0]);
        if ($ch eq ';') {
            return $here unless $depth;
        } elsif ($ch =~ /[(\[{]/) {
            $depth++;
        } else {
            return $here unless $depth;
            $depth--;
            return $here + 1 if $paren && !$depth && $ch eq ')';
        }
    }
    return;
}

# The call text from $start (its name) when the name ends at $at, from the
# comment-blanked copy; undef if the call does not end.
sub _call_text {
    my ($m, $start, $at) = @_;
    my $end = _call_end($m, $at);
    return unless defined $end;
    my $t = substr $m->{nc}, $start, $end - $start;
    $t =~ s/\s+\z//;
    return $t;
}

# The top-level arguments of the call whose name ends at $at, as trimmed text
# from the comment-blanked copy. A `{ ... }` block right after the name is
# returned as the first argument, marked by its braces.
sub _call_args {
    my ($m, $at) = @_;
    my $end = _call_end($m, $at) // return;
    my $scan = $m->{scan};
    my ($s, $e) = ($at, $end);
    if (substr($scan, $s, $e - $s) =~ /\A(\s*)\(/) {
        $s += length($1) + 1;
        $e-- if substr($scan, $e - 1, 1) eq ')';
    }
    my (@args, $depth);
    my $from = $s;
    $depth = 0;
    for (my $i = $s; $i < $e; $i++) {
        my $ch = substr $scan, $i, 1;
        if ($ch =~ /[(\[{]/) {
            $depth++;
        } elsif ($ch =~ /[)\]}]/) {
            $depth--;
            # The block of `system { $p } @a` is an argument of its own.
            if (!$depth && $ch eq '}' && substr($scan, $from, $i - $from) =~ /\A\s*\{/) {
                push @args, [$from, $i + 1];
                $from = $i + 1;
            }
        } elsif (!$depth && ($ch eq ',' || substr($scan, $i, 2) eq '=>')) {
            push @args, [$from, $i];
            $from = $i + ($ch eq ',' ? 1 : 2);
        }
    }
    push @args, [$from, $e];
    my @text = map {
        (my $t = substr $m->{nc}, $_->[0], $_->[1] - $_->[0]) =~ s/\A\s+|\s+\z//g;
        $t;
    } @args;
    return grep { length } @text;
}

# The call enclosing $off: [start of its name, end of its name], or undef.
sub _enclosing_call {
    my ($m, $off) = @_;
    my $depth = 0;
    for (my $i = $off - 1; $i >= 0; $i--) {
        my $ch = substr $m->{scan}, $i, 1;
        if ($ch =~ /[)\]}]/) { $depth++; next }
        next unless $ch =~ /[(\[{]/;
        if ($depth) { $depth--; next }
        return unless $ch eq '(';
        return unless substr($m->{scan}, 0, $i) =~ /([\w:]+)\s*\z/;
        return [$-[1], $+[1]];
    }
    return;
}

# The named sub enclosing $off, or ''.
sub _sub_at {
    my ($m, $off) = @_;
    $m->{subs} //= do {
        my @subs;
        my $scan = $m->{scan};
        while ($scan =~ /\bsub\s+(\w+)\b[^{;]*\{/g) {
            my ($name, $open) = ($1, $+[0] - 1);
            push @subs, [$open, _closer(\$scan, $open + 1, length $scan) // length $scan, $name];
        }
        \@subs;
    };
    my $best;
    for my $s (@{ $m->{subs} }) {
        $best = $s if $s->[0] < $off && $off < $s->[1] && (!$best || $s->[0] > $best->[0]);
    }
    return $best ? $best->[2] : '';
}

# Programs that are, or run their arguments as, a command line: shells, script(1)
# (whose -c string a shell runs), and the wrappers that exec their arguments
# (`system('timeout', 5, 'sh', '-c', $s)`).
my %SHELLS = map { $_ => 1 } qw(sh bash dash zsh ksh csh tcsh fish script);
my %SHELL_OR_WRAPPER = (%SHELLS, map { $_ => 1 } qw(
    env timeout nice nohup setsid stdbuf xargs sudo doas exec chroot
));

# A whole variable, an element subscripted by a word or a variable, or the
# array one holds ($HELPER, @cmd, $^X, $o{script}, $a[0], $x->{k}, @{ $a{cmd} }):
# no operator or quote, so no literal can hide in it.
my $SUBSCRIPTS     = qr/(?:(?:->)?(?:\[[\w\$]*\]|\{[\w\$]*\}))*/;
my $WHOLE_VARIABLE = qr/\A(?:[\$\@](?:\^\w|\w+(?:::\w+)*)$SUBSCRIPTS
                           |\@\{\s*\$\w+$SUBSCRIPTS\s*\})\z/x;

# A CwF runner (CWF::IO's capture_cmd and run_quiet, the tests' run_cmd and
# run_cmd_bytes) execs its program with no shell, so a value can reach a shell
# only through a shell or wrapper named as the program. A shell passes when it
# runs a literal script with -c: a value then arrives as a positional parameter,
# never as script text. A program in a whole variable passes, as exec's block
# form does, and so does an interpolated string, judged by its last path
# component when that is literal. Any other form (qw(), q{}, a bareword, an
# expression, a quoted key, a call not parsed) is not read, so it is a spawn.
sub _runner_ok {
    my ($prog, @rest) = @_;
    $prog //= '';
    return 1 if $prog =~ $WHOLE_VARIABLE;
    my $base;
    my ($str) = $prog =~ /\A"([^"]*)"\z/;
    if (defined $str && $str =~ /[\$\@]/) {
        ($base) = $str =~ m{(?:\A|/)([\w.+-]+)\z};
        return 1 unless defined $base;
    } else {
        $base = _program_base($prog) // return 0;
    }
    return 1 unless $SHELL_OR_WRAPPER{$base};
    # script(1) takes no positional parameters, and getopt reads any later
    # argument as an option (a second -c, -O <file>): every one is literal.
    return List::Util::all { defined _literal_text($_) } @rest[1 .. $#rest]
        if $base eq 'script' && (_literal_text($rest[0]) // '') eq '-c';
    return $SHELLS{$base}
        && (_literal_text($rest[0]) // '') eq '-c'
        && defined _literal_text($rest[1]);
}

# A pipe open mode, with or without layers ('-|', '|-', '-|:raw').
my $PIPE_MODE = qr/\A\s*(?:-\||\|-)\s*(?::.*)?\z/s;

# The basename of $text when it is a one-word literal, else undef.
sub _program_base {
    my ($text) = @_;
    my ($word) = grep { defined } ($text // '') =~ /\A(?:'([\w.\/+-]+)'|"([\w.\/+-]+)")\z/;
    return unless defined $word;
    (my $base = $word) =~ s{.*/}{};
    return $base;
}

# True when $text is a one-word literal whose basename names no shell.
sub _plain_program {
    my $base = _program_base($_[0]);
    return defined $base && !$SHELL_OR_WRAPPER{$base};
}

# IO::File's open, given its arguments after the handle: one argument is a
# 2-argument open, so the file must be a literal with no `|`; with more, the
# mode must be.
sub _io_file_open_ok {
    my @a = @_;
    return 0 unless @a;
    my $checked = _literal_text(@a > 1 ? $a[1] : $a[0]);
    return defined $checked && $checked !~ /\|/;
}

# The text of a literal mode argument, or undef when it is not a literal.
sub _literal_text {
    my ($text) = @_;
    my ($t) = grep { defined } ($text // '') =~ /\A(?:'([^'\\]*)'|"([^"\\\$\@]*)")\z/;
    return $t;
}

sub _find_shell_spawns {
    my ($m) = @_;
    my @hits = map { [$_, _summarise(substr $m->{nc}, $_, 80)] } @{ $m->{spawns} };
    my $scan = $m->{scan};
    # A plain word trie, not a lookbehind before an alternation: that shape
    # defeats the regex optimiser and cost half the check's time (NFR1).
    while ($scan =~ /\b(system|exec|open[23]?|readpipe|IPC::Cmd::run(?:_forked)?|IO::Pipe|IO::File|FileHandle|run_cmd(?:_bytes)?|capture_cmd|run_quiet)\b/g) {
        my ($name, $off, $at) = ($1, $-[1], $+[1]);
        # POSIX::system always passes its one argument to a shell; `->open`
        # is IO::File's (or a subclass's) open on a handle made earlier.
        my $is_posix_system = $name eq 'system'
                           && _before(\$scan, $off, length 'POSIX::') eq 'POSIX::';
        my $is_method_open  = $name eq 'open'
                           && _before(\$scan, $off, $NEAR_CHARS) =~ /->\s*(?:\w+::)*\z/;
        my $is_runner       = $name =~ /\A(?:run_cmd|capture_cmd|run_quiet)/;
        my $prefixes = $is_runner ? qr/(?:CWF::IO::|CWFTest::Fixtures::)\z/
                                  : qr/(?:CORE::(?:GLOBAL::)?|IPC::Open[23]::)\z/;
        next unless $is_posix_system || $is_method_open
                 || (_qualified_ok($scan, $off, $prefixes)
                     && _is_call_word($scan, $off, length $name));
        $name =~ s/\A.*:://;
        my @args = _call_args($m, $at);
        my $text = _call_text($m, $off, $at);
        my $ok;
        if ($is_posix_system) {
            $ok = 0;
        } elsif ($is_runner) {
            # capture_cmd and the tests' run_cmd take an options hash first.
            $ok = _runner_ok($name eq 'run_quiet' ? @args : @args[1 .. $#args]);
        } elsif ($is_method_open) {
            $ok = substr($scan, $at, $NEAR_CHARS) =~ /\A\s*\(/ && _io_file_open_ok(@args);
        } elsif ($name eq 'system' || $name eq 'exec') {
            my ($block) = ($args[0] // '') =~ /\A\{\s*(.*?)\s*\}\z/s;
            $ok = defined $block ? !($block =~ /\A['"]/ && !_plain_program($block))
                                 : _plain_program($args[0]);
        } elsif ($name eq 'open') {
            my $mode = _literal_text($args[1]);
            if (@args == 2) {
                $ok = defined $mode && ($mode !~ /\|/ || $mode =~ /\A\s*(?:-\||\|-)\s*\z/);
            } else {
                $ok = defined $mode && ($mode !~ $PIPE_MODE || _plain_program($args[2]));
            }
        } elsif ($name eq 'File' || $name eq 'FileHandle') {
            # IO::File->new(...), ->open(...) or IO::File::open($fh, ...), and
            # FileHandle's, which are IO::File's. Any other use but `use`,
            # `require` or `no` fails closed, `IO::File->new` with no
            # arguments included.
            if (substr($scan, $at, $NEAR_CHARS) =~ m{ \A \s* (?: -> \s* (?:new|open) | :: (?<function>open) ) \s* (?=\() }x) {
                my ($is_function_form, $args_at) = (defined $+{function}, $at + $+[0]);
                my @a = _call_args($m, $args_at);
                shift @a if $is_function_form;
                $ok = _io_file_open_ok(@a);
            } else {
                $ok = _before(\$scan, $off, 16) =~ /\b(?:use|require|no)\s+\z/;
            }
        } elsif ($name =~ /\Aopen([23])\z/) {
            # A command of two or more arguments is exec'd with no shell, as a
            # runner's is, so a literal program takes the runner's rule.
            my @cmd = @args[$1 .. $#args];
            $ok = (@cmd > 1 && defined _literal_text($cmd[0])) ? _runner_ok(@cmd)
                                                                : _plain_program($cmd[0]);
        } elsif ($name eq 'run' || $name eq 'run_forked') {
            my %kv = @args % 2 ? () : @args;
            my ($first) = ($kv{command} // '') =~ /\A\[\s*([^,\]]*?)\s*[,\]]/;
            $ok = _plain_program($first);
        } elsif ($name eq 'Pipe') {
            my $call = $text // '';
            $ok = $call !~ /->\s*(?:reader|writer)\s*\(\s*([^,)]*?)\s*[,)]/ || _plain_program($1);
        } else {
            $ok = 0;    # readpipe
        }
        push @hits, [$off, $text] unless $ok;
    }
    return @hits;
}

# A word found after `::` is another package's sub unless the package is one of
# those $prefixes names (CORE::open is open; Foo::open is not).
sub _qualified_ok {
    my ($scan, $off, $prefixes) = @_;
    my $before = _before(\$scan, $off, 24);
    return 1 unless $before =~ /::\z/;
    return $before =~ $prefixes;
}

sub _find_raw_io {
    my ($m) = @_;
    my $scan = $m->{scan};
    my @hits;
    my $qualified = qr/(?:CORE::(?:GLOBAL::)?|File::Temp::|JSON::PP::|IPC::Open[23]::)\z/;
    while ($scan =~ /\b(open[23]?|sysopen|sysread|syswrite|binmode|tempfile|decode_json|encode_json|pipe|follow|Encode|utf8|IO::File|FileHandle|IO::Pipe|IPC::Open[23]|IPC::Cmd|File::Temp)\b/g) {
        my ($word, $off, $at) = ($1, $-[1], $+[1]);
        my $after = substr $scan, $at, $NEAR_CHARS;
        if ($word eq 'utf8') {
            if (_before(\$scan, $off, 8) =~ /->\s*\z/) {
                next if $after =~ /\A\s*\(\s*0\s*\)/;      # ->utf8(0) turns it off
                push @hits, [$off, _call_text($m, $off, $at)];
                next;
            }
            next unless $after =~ /\A::(?:encode|decode|upgrade|downgrade)\b/;
            push @hits, [$off, _call_text($m, $off, $at + $+[0])];
        } elsif ($word eq 'Encode') {
            next unless $after =~ /\A::\w+/;
            push @hits, [$off, _call_text($m, $off, $at + $+[0])];
        } elsif ($word eq 'File::Temp') {
            next unless $after =~ /\A\s*->\s*new\b/;
            push @hits, [$off, _call_text($m, $off, $at + $+[0])];
        } elsif ($word eq 'follow') {
            next unless $after =~ /\A\s*=>\s*1\b/;
            my $call = _enclosing_call($m, $off);
            push @hits, $call ? [$call->[0], _call_text($m, @$call)] : [$off, _call_text($m, $off, $at)];
        } elsif ($word =~ /::/ || $word eq 'FileHandle') {
            # IPC::Open3::open3 is found at open3; the module name itself is a use.
            next if $after =~ /\A::/;
            push @hits, [$off, _call_text($m, $off, $at)];
        } else {
            next if $word eq 'pipe' && $after !~ /\A\s*\(/;
            next unless _qualified_ok($scan, $off, $qualified) && _is_call_word($scan, $off, length $word);
            push @hits, [$off, _call_text($m, $off, $at)];
        }
    }
    return @hits;
}

# Strip POD blocks (=head1 ... =cut) and #-comments, preserving the shebang
# and string literals well enough for the regex-based checks below. This is
# heuristic, not a full Perl parser — good enough for an audit-grade check.
sub _strip_pod_and_comments {
    my ($src) = @_;

    $src =~ s/^=\w+.*?^=cut\s*$//msg;

    my @out;
    # `split /^/` keeps each line's terminator, so the blanking sentinel and
    # the rejoin both change with it. All three are one conversion: a blanked
    # line must still carry its "\n" or the join glues it to its neighbour, and
    # $code is matched ^-anchored below — so a glued line makes a rule stop
    # matching, or start, against text that no longer has the line structure it
    # was written for.
    my @lines = split /^/, $src;
    for my $i (0 .. $#lines) {
        my $ln = $lines[$i];
        if ($i == 0 && $ln =~ /\A\#!/) {
            push @out, $ln;
            next;
        }
        # Drop only obvious comments: line starts with optional whitespace
        # then '#'. Inline trailing comments after code are left in place to
        # avoid mangling regex literals like qr/#/, which are rare in our
        # scripts but possible.
        $ln = "\n" if $ln =~ /\A\s*\#/;
        push @out, $ln;
    }
    return join '', @out;
}

# Find captured git invocations of path-emitting subcommands. Returns the
# matched substrings so the caller can run -z presence checks on each.
sub _find_git_captures {
    my ($code) = @_;
    my @hits;

    # qx{...} / qx(...) / qx[...]
    while ($code =~ /(qx\s*\{[^}]*\bgit\s+(?:$PATH_CMDS)\b[^}]*\})/sg) {
        push @hits, $1;
    }
    while ($code =~ /(qx\s*\([^)]*\bgit\s+(?:$PATH_CMDS)\b[^)]*\))/sg) {
        push @hits, $1;
    }
    while ($code =~ /(qx\s*\[[^\]]*\bgit\s+(?:$PATH_CMDS)\b[^\]]*\])/sg) {
        push @hits, $1;
    }

    # Backticks
    while ($code =~ /(`[^`]*\bgit\s+(?:$PATH_CMDS)\b[^`]*`)/sg) {
        push @hits, $1;
    }

    # open ... '-|' ... 'git' ... 'status'|... up to the next ';'. Captures
    # both forms — open(my $fh, '-|', 'git', ...) and the bareword
    # open my $fh, '-|', 'git', ... — by terminating on the statement
    # boundary instead of the closing paren. Either form is valid Perl;
    # bounding on ';' keeps both in scope without a parens-counting parser.
    while ($code =~ /(open\s*\(?[^;]*?['"]-\|['"][^;]*?['"]git['"][^;]*?['"](?:$PATH_CMDS)['"][^;]*)(?=;|\z)/sg) {
        push @hits, $1;
    }

    # The shared call form (Task 272): capture_git({...}, 'ls-files', ...), and
    # the two file-local delegating adapters that keep the bare-args signature
    # (capture_git_soft, capture_git_lines). Without this arm every migrated
    # call becomes invisible to the -z rule and the guarantee lapses silently —
    # the migration would have bought correctness at the price of enforcement.
    #
    # THE OPTION HASH MAY NEST ONE LEVEL, because `env => { … }` is a documented
    # option and the first cut's `\{[^{}]*\}` could not cross the inner brace —
    # so adding `env =>` to a compliant call made it vanish from this rule with no
    # signal. That is the failure mode this arm exists to prevent, reintroduced by
    # the arm itself.
    #
    # LIMITATIONS, two, both the generic limit of a regex standing in for a parser:
    # the subcommand must be a LITERAL argument, so a caller assembling
    # `my @a = ('ls-files', @rest)` and passing @a is not matched; and it must be
    # the FIRST one, so a call leading with `-c <setting>` or `-C <dir>` before the
    # subcommand is not matched either. Neither is signalled. Both shapes exist in
    # the tree today, and each that lists paths passes -z — but nothing here
    # checks that, which is said here rather than left to be discovered.
    my $opt_hash = qr/\{ (?: [^{}] | \{ [^{}]* \} )* \}/x;
    while ($code =~ /(capture_git(?:_soft|_lines)?\s*\(\s*(?:$opt_hash\s*,\s*)?['"](?:$PATH_CMDS)['"][^;]*)(?=;|\z)/sg) {
        push @hits, $1;
    }

    return @hits;
}

# True if the captured statement contains -z as a token in any quote style.
sub _has_z {
    my ($cap) = @_;
    return 1 if $cap =~ /(?<![\w-])-z(?![\w-])/;
    return 0;
}

# Compress whitespace/newlines so the violation actual-value stays on one line.
sub _summarise {
    my ($s) = @_;
    $s =~ s/\s+/ /g;
    $s =~ s/\A\s+|\s+\z//g;
    return length($s) > 120 ? substr($s, 0, 117) . '...' : $s;
}

sub _violation {
    my ($file, $field, $actual, $expected, $fix) = @_;
    return {
        category => 'CONVENTIONS',
        file     => $file,
        field    => $field,
        actual   => $actual,
        expected => $expected,
        fix      => $fix,
    };
}

1;
