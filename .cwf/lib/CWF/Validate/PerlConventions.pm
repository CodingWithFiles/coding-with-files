package CWF::Validate::PerlConventions;
#
# CWF::Validate::PerlConventions - Perl convention checker
#
# Walks .cwf/scripts/ and .cwf/lib/CWF/ and asserts the conventions in:
#
#   - Universal Perl rules:  docs/conventions/perl.md
#   - Git path-handling:     docs/conventions/git-path-output.md
#   - Phase-set contract:    .cwf/docs/abstractions/central-template-pool.md
#
# Rules. Rows 1-8 of these live in @SOURCE_RULES below and are described there,
# one row each; this list names them so a reader arriving at the file sees the
# whole set, and it has to be extended when a row is. It was already two rows
# behind when Row 6 was added, which is what a second copy of a list does — the
# rows are the source of truth, this is the map.
#
#   - Source-pragma:  every Perl file (script or module) declares 'use utf8;'
#                     unconditionally. Enforced on all files, regardless of
#                     whether non-ASCII bytes are currently present, so that
#                     adding a literal later cannot silently produce double-
#                     encoded output under PERL5OPT=-CDSLA (the Task 115
#                     failure mode).
#   - Shebang:        every Perl script in scan roots uses '#!/usr/bin/env perl'.
#                     Hardcoded '-C' flags on the kernel shebang line are
#                     rejected. Runtime I/O flags belong in PERL5OPT
#                     (the canonical value is '-CDSLA').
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
#   - Interpolation:  no git command captured through an interpolating
#                     backtick or qx. (@SOURCE_RULES row 7.)
#   - Task tree:      the walker's primitives are called from CWF::TaskPath
#                     only; everything else walks through walk_task_tree.
#                     (@SOURCE_RULES row 8.)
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
    # LIMITATION, stated rather than discovered: the rule cannot reliably match
    # the angle-bracket glob form, which is lexically ambiguous with readline
    # (`<$fh>`). None exists in the scan roots today. The Git -z rule already
    # carries a limitation of the same shape.
    {
        field   => 'glob_enumeration',
        pattern => qr/(?:(?<!\w)glob|(?<!\w)csh_glob|File::Glob::csh_glob)\s*[("'\$]/,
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

    # ROW 7 (Task 272) — never capture git through an interpolating backtick.
    #
    # A backtick or interpolating qx builds a SHELL COMMAND STRING, so every byte
    # a variable contributes is re-parsed by /bin/sh. task-workflow.d/delete
    # interpolated a branch name UNQUOTED into a rev-parse, where whitespace
    # splits the argument and a metacharacter executes; two more sites wrapped
    # the value in single quotes, which a single quote in the value escapes. The
    # list form has no shell to escape to: CWF::Common::capture_git hands each
    # argument to execvp whole, whatever bytes it holds.
    #
    # ANCHORED ON git, AND THIS NARROWS THE RULE — stated rather than implied. A
    # non-git interpolating capture is NOT reported. Measured, not judged: over
    # the scan roots, "any interpolating capture" hit 11 sites, 3 true and 8
    # false, and buying those 3 would have cost an eight-entry exemption list.
    # Anchored on git it hits exactly the 3 and needs no exemption set at all,
    # which is why this row's exempt is a flat 0.
    #
    # THE SUBCOMMAND MUST BE A REAL WORD AFTER REAL WHITESPACE, and that is what
    # keeps this file out of its own scan. _find_git_captures below contains
    # backticked, git-containing, interpolating regex LITERALS; in those the
    # character after the subcommand position is an escape, not a space, so they
    # are not command text and this row does not fire on them. Rows 1 and 6
    # record the same trap; this is the third time it has been worth writing
    # down, and here it is load-bearing rather than cosmetic.
    #
    # THE SIGIL CLASS ADMITS `${name}` AS WELL AS `$name`. It did not in the first
    # cut, and that is the whole defect in miniature: `` `git rev-parse ${branch}` ``
    # is the brace-delimited spelling of the exact construct the row bans, it
    # occurs 28 times across 13 files under .cwf/, and it looks more careful than
    # the form that fired. A rule written to catch a recurrence that misses the
    # tidier spelling of it is a hole, not a net — row 3 records the same lesson
    # about `^` versus `\A`.
    #
    # RESIDUAL, stated to the standard rows 4 and 6 set: a capture whose git
    # token is itself in a variable is invisible to this row, as is the
    # non-interpolating spelling qx'' (which needs no rule — it interpolates
    # nothing). Versioning.pm's unchecked non-interpolating rev-parse is
    # likewise out of reach by design: it has the other defect, not this one.
    # And the row scans only @SCAN_ROOTS, so `t/` is not covered at all.
    {
        field   => 'git_capture_interpolation',
        pattern => qr{
            (?: `        [^`\n]*  \bgit\s+[a-z][-a-z]*  [^`\n]*  (?<![\\\w])[\$\@][\w\{]  [^`\n]*  `
              | qx\s*\{  [^\}\n]* \bgit\s+[a-z][-a-z]* [^\}\n]* (?<![\\\w])[\$\@][\w\{] [^\}\n]* \}
              | qx\s*\(  [^)\n]*  \bgit\s+[a-z][-a-z]*  [^)\n]*  (?<![\\\w])[\$\@][\w\{]  [^)\n]*  \)
              | qx\s*\[  [^\]\n]* \bgit\s+[a-z][-a-z]* [^\]\n]* (?<![\\\w])[\$\@][\w\{] [^\]\n]* \]
              | qx\s*/   [^/\n]*  \bgit\s+[a-z][-a-z]*  [^/\n]*  (?<![\\\w])[\$\@][\w\{]  [^/\n]*  /
            )
        }x,
        exempt  => sub { 0 },
        actual   => 'an interpolating shell capture of a git command',
        expected => 'a CWF::Common::capture_git call',
        fix      => sub {
            "Call CWF::Common::capture_git in $_[0] instead — an interpolated capture builds a shell command string, so a value containing whitespace splits into several arguments and one containing a metacharacter or a quote is executed. capture_git passes every argument to execvp directly, and returns a decoded status so a failed read is distinguishable from an empty result (see docs/conventions/perl.md)."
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
    #     a layout-derived wf-step file) and :1116 (an lstat loop over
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

# Calls exempt from the Git -z rule, KEYED ON FILE **AND** ON THE CALL ITSELF.
#
# Every other exemption set in this file is keyed on $rel alone, and that idiom
# will not do here: all three entries live in ONE file, so a file-keyed entry
# would switch -z enforcement off for the whole of security-review-changeset —
# including its four compliant calls and every one written afterwards. That is
# precisely the enforcement the new arm below exists to buy, spent on the day it
# arrives. Same reasoning as @GRANDFATHERED otherwise: hard-coded, so adding one
# is a source edit visible in review, and each carries its reason.
#
# A capture is exempt only when NO PATH LIST IS PARSED out of its output.
#
# TWO entries covering THREE call sites — the counts are not interchangeable, and
# the first draft of this header used them as if they were.
our %GIT_Z_CALL_EXEMPT = (
    '.cwf/scripts/command-helpers/security-review-changeset' => [
        # The changeset body and the doc body: a patch is captured and written
        # out whole. Nothing splits a path out of it, and -z would change the
        # diff format the reviewers read.
        qr/\bcapture_git\s*\(\s*'diff'\s*,\s*"\$anchor"\s*,\s*'--'/,
        # count_production_lines reads only --numstat's two numeric columns; the
        # call's own comment records why quoting cannot misclassify them.
        qr/\bcapture_git\s*\(\s*'diff'\s*,\s*'--numstat'/,
    ],
);

# True when this specific capture is exempted for this file. The call text is
# matched, not just the filename — see %GIT_Z_CALL_EXEMPT.
sub _git_z_exempt {
    my ($rel, $cap) = @_;
    my $entries = $GIT_Z_CALL_EXEMPT{$rel} or return 0;
    for my $re (@$entries) {
        return 1 if $cap =~ $re;
    }
    return 0;
}

# Where hook scripts live: Claude Code hooks, and the git hook parts CwF
# installs (outside @SCAN_ROOTS, so only this rule reads them). Every Perl
# script under these must carry $HOOK_TRAP_LINE (Task 289.2, D3): a hook keeps
# its own exit code on a broken task tree, whatever it happens to reach today.
our @HOOK_ROOTS = ('.cwf/scripts/hooks', '.cwf/templates/install/githooks');
our $HOOK_TRAP_LINE = q[{ no warnings 'once'; $CWF::TaskPath::TRAP_BROKEN_TREE = 1 }];

sub validate {
    my ($git_root) = @_;
    my %allow = map { $_ => 1 } @GRANDFATHERED;
    my @violations;

    for my $root (@SCAN_ROOTS) {
        my $abs = "$git_root/$root";
        next unless -d $abs;
        File::Find::find({
            no_chdir => 1,
            wanted   => sub {
                return unless -f $File::Find::name;
                my $rel = File::Spec->abs2rel($File::Find::name, $git_root);
                _check_file($File::Find::name, $rel, \%allow, \@violations);
            },
        }, $abs);
    }

    # Hook roots fail closed (Task 289.5): what cannot be read is a violation,
    # never "no hooks". A root that is absent is skipped, and so is a plain file
    # there, as before. A symlinked root (dangling or not) is a violation:
    # File::Find would not descend into it, so its hooks would go unchecked.
    for my $root (@HOOK_ROOTS) {
        my $abs = "$git_root/$root";
        unless (lstat $abs) {
            push @violations, _hook_unreadable($root, "$!") unless $!{ENOENT};
            next;
        }
        if (-l _) { push @violations, _hook_unreadable($root, 'is a symlink'); next }
        next unless -d _;
        my %reported;
        my $report = sub {
            my ($path, $why) = @_;
            my $rel = File::Spec->abs2rel($path, $git_root);
            push @violations, _hook_unreadable($rel, $why) unless $reported{$rel}++;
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
        File::Find::find({
            no_chdir => 1,
            wanted   => sub {
                my $path = $File::Find::name;
                if (-d $path && !-l $path) {
                    $report->($path, 'not readable and searchable') unless -r _ && -x _;
                    return;
                }
                return unless -f $path && !-l $path;
                my $src = _slurp($path);
                return $report->($path, "$!") unless defined $src;
                _check_hook_trap($src, File::Spec->abs2rel($path, $git_root), \@violations);
            },
        }, $abs);
    }

    return @violations;
}

sub _hook_unreadable {
    my ($rel, $why) = @_;
    my $shown = CWF::TaskPath::diag_path($rel);
    return _violation($shown, 'hook_unreadable', 'unreadable (' . CWF::TaskPath::diag_path($why) . ')',
        'readable',
        "Fix the permissions of $shown: a hook that cannot be read cannot be checked for "
      . 'the broken-task-tree trap.');
}

# The text of a hook that Perl runs, for the trap-line check alone: POD (closed
# or running to the end of the file), full-line comments, and everything after
# __END__ or __DATA__ removed — POD first, so an __END__ inside POD cannot cut
# early. Stricter than _strip_pod_and_comments, which the source rules keep:
# for them, hiding a heredoc that holds a bare __END__ line would loosen a check.
sub _hook_code {
    my ($src) = @_;
    my $code = _strip_pod_and_comments($src);
    $code =~ s/^=\w+.*\z//ms;
    $code =~ s/^[ \t]*__(?:END|DATA)__\b.*\z//ms;
    return $code;
}

# A required-presence rule, not a @SOURCE_RULES row (those flag a forbidden
# pattern). A file that is not a Perl script (hook-stub is shell) is skipped;
# the caller reports one it cannot read, since its language cannot be told.
sub _check_hook_trap {
    my ($src, $rel, $violations) = @_;
    return unless $src =~ m{\A\#!\S*/(?:env\s+)?perl\b};
    return if _hook_code($src) =~ /^\Q$HOOK_TRAP_LINE\E[ \t]*$/m;
    my $shown = CWF::TaskPath::diag_path($rel);
    push @$violations, _violation(
        $shown, 'hook_trap',
        '(missing)', $HOOK_TRAP_LINE,
        "Add the line \"$HOOK_TRAP_LINE\" after the use lines of $shown — every hook sets "
      . 'the broken-task-tree trap, so a broken tree cannot change its exit code '
      . '(see docs/conventions/perl.md and CWF::TaskPath::broken_tree).',
    );
    return;
}

sub _check_file {
    my ($abs, $rel, $allow, $violations) = @_;

    my $src = _slurp($abs);
    return unless defined $src;

    my ($first_line) = $src =~ /\A([^\n]*)/;
    $first_line //= '';
    my $is_script = $first_line =~ m{\A\#!\S*/(?:env\s+)?perl\b};
    my $is_module = $src =~ /^package\s+CWF::/m;
    return unless $is_script || $is_module;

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
            "Add 'use utf8;' after 'use strict; use warnings;' in $rel — every CWF Perl file declares the source pragma unconditionally so future non-ASCII literals cannot silently double-encode under PERL5OPT=-CDSLA.",
        );
    }

    # The source rules (see @SOURCE_RULES). One table, walked once, so
    # adding a fourth route to the same defect is a row rather than a fourth
    # bespoke `if` written in whatever shape its author reached for.
    for my $rule (@SOURCE_RULES) {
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
            eval { $checker->parse_from_file($abs, $sink); 1 };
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

    return unless $is_script;

    # Shebang: every Perl script in scan roots uses '#!/usr/bin/env perl'.
    # Hardcoded -C flags on the kernel shebang line fail two ways: kernel
    # shebang-argv parsing variance across platforms, and "too late for
    # -CDSLA" when PERL5OPT already supplies some -C flags (Task 137).
    # Runtime I/O flags belong in PERL5OPT.
    if ($first_line !~ m{\A\#!/usr/bin/env perl\s*\z}) {
        push @$violations, _violation(
            $rel, 'shebang',
            $first_line, '#!/usr/bin/env perl',
            "Change shebang to '#!/usr/bin/env perl' in $rel — kernel-line -C flags are unportable across kernels and conflict with PERL5OPT. Set PERL5OPT=-CDSLA in your environment for UTF-8 I/O and \@ARGV decoding (see docs/conventions/perl.md).",
        );
    }

    return if $allow->{$rel};

    # Git output-capture: scripts only. Grandfathered files bypass this rule.
    my @captures = _find_git_captures($code);
    for my $cap (@captures) {
        next if _has_z($cap);
        next if _git_z_exempt($rel, $cap);
        push @$violations, _violation(
            $rel, 'git_z',
            _summarise($cap), 'invocation including -z',
            "Add '-z' to the git invocation in $rel; path-emitting git subcommands must be NUL-separated (see docs/conventions/git-path-output.md).",
        );
    }

    return;
}

sub _slurp {
    my ($path) = @_;
    open my $fh, '<:raw', $path or return;
    local $/;
    my $c = <$fh>;
    close $fh;
    return $c;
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
    # was written for. (This module reports no line numbers; the hazard here is
    # the violation SET changing, not a shifted "line N".)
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
    # the tree today and neither emits a path list, so they are outside the rule on
    # the merits — but they are outside it by evasion rather than by an exemption
    # entry carrying its reason, which is a weaker thing and is said here rather
    # than left to be discovered.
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
