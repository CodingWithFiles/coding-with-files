package CWF::Common;
#
# CWF::Common - Common utilities for CWF command helpers
#
# Shared helpers for the command helpers: git capture, scratch paths, review
# records and error formatting.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp ();
use Cwd ();
use File::Basename ();
use File::Spec ();
use CWF::IO qw(append_text capture_cmd run_quiet decode_text encode_text read_context_block read_text);

our @EXPORT_OK = qw(resolve_renamed_flag capture_git json_text git_failed status_records status_record_class printable pinned_git isolated_git_opts mark_text_paths format_error parse_semver version_cmp find_git_root resolve_head_sha generate_slug scratch_parent encode_project_dir scratch_dir scratch_fail_hint path_contained owned_and_private changeset_reviewers is_changeset_reviewer reviewer_from_agent_type reviewer_from_plan_agent_type reviewer_and_family_from_agent_type review_report_path append_diagnostic append_record standing_requirements_path md_section md_normalise_section RUN_MARKER_TTL REVIEW_RETENTION run_marker_path run_marker_family_for_phase run_marker_text parse_run_marker read_run_marker mint_run_id run_ledger_path run_ledger_lock_path capture_lock_path review_state_parent is_run_id review_lock ledger_entry_text read_ledger read_ledger_entry masked_free_text_ok record_free_text_ok masked_report_ok $MASKED_FREE_TEXT_MAX capture_record_path capture_record_line capture_record_admits run_key preserved_report_path preserved_run_path preserved_rel round_file_path context_records_of run_key_epoch skip_reason_state skip_admitted parse_skipped skipped_text window_prefix_text $SKIP_NAME_RE $SKIP_PAIR_RE @REVIEW_STATES @ROUND_LENS_STATES $REPORT_TAIL_RE $STATE_LINE_RE $SUMMARY_LINE_RE $REPORT_LINE_RE $RUN_KEY_RE $RUN_KEY_ATOM $SESSION_ID_RE $TOOL_USE_ID_RE shell_quote $REV_RE $MASKED_RE $WINDOW_PREFIX_RE
                    @REVIEW_FAMILIES @GIT_LOCATION_VARS read_free_text_file free_text_refusal_is_content $LINE_BREAKING
                    $INVISIBLE_OR_UNASSIGNED);

# A value that reaches an output line or a wf file must not carry a line break:
# it could forge a line, or a field. \p{Cc} covers C1 as well as C0, since ARGV
# is decoded under -CA; Zl/Zp (U+2028/9) are line breaks to a Unicode reader.
our $LINE_BREAKING = $CWF::IO::LINE_BREAKING;

our $INVISIBLE_OR_UNASSIGNED = $CWF::IO::INVISIBLE_OR_UNASSIGNED;

# The canonical scratch base: the per-uid writable session temp. Derived purely
# from the effective UID so the SAME path is produced in every process context —
# the unsandboxed context-inject hook, the sandboxed Bash tool, and an off-sandbox
# fallback — which is what makes path-based permissions hold regardless of sandbox
# mode (Task 229). $TMPDIR is deliberately NOT read: it varies by context and can
# already contain a cwf-<slug> segment, which caused path doubling and hook/writer
# divergence (Task 229 bug report). Overridable so tests can point at a tempdir
# instead of the real shared /tmp/claude-<uid>. The initialiser MUST run once at
# load — declaring it inside the sub would re-run every call and clobber a test's
# `local` override. Linux/WSL2 only: on a macOS Seatbelt sandbox the writable temp
# is under /var/folders, so this fails closed (documented known limitation; see
# .cwf/docs/conventions/tmp-paths.md and the BACKLOG platform-specific-base item).
our $SCRATCH_BASE = "/tmp/claude-$>";   # $> = effective UID

# The <num> of a scratch leaf `task-<num>`: one definition for the writer
# (scratch_dir) and the free-text reader's leaf check.
my $SCRATCH_TASK_NUM = qr/[0-9]+(?:\.[0-9]+)*/aa;

# A renamed helper flag (Task 306, D3): the value given under either name, and
# the name used, as ($value, $name_used); (undef, undef) when neither was given.
# The old name warns once on stderr, naming the flags and never the value (it
# is caller input). Both names with different values is a usage error: exit 1,
# the usage exit of every caller. Removed with the old names next minor.
sub resolve_renamed_flag {
    my (%a) = @_;
    my ($new, $old) = @a{qw(new_value old_value)};
    if (defined $old) {
        warn "$a{prog}: $a{old} is renamed $a{new}; use $a{new}\n";
        if (defined $new && $new ne $old) {
            warn "$a{prog}: $a{old} and $a{new} were given different values; give one\n";
            exit 1;
        }
    }
    return ($new, $a{new}) if defined $new;
    return ($old, $a{old}) if defined $old;
    return (undef, undef);
}

# Format error message consistently
# Args: $type (error type), $message (error message), $usage (optional usage string)
# Returns: formatted error string
sub format_error {
    my ($type, $message, $usage) = @_;
    my $output = "Error: $message\n";
    $output .= "\nUsage: $usage\n" if $usage;
    return $output;
}

# Parse a semver tag of the form vX.Y.Z
# Args: $tag (string, e.g. "v1.0.113")
# Returns: list (major, minor, patch) as numeric scalars; empty list on parse failure
sub parse_semver {
    my ($tag) = @_;
    return () unless defined $tag;
    my @p = ($tag =~ /\Av([0-9]+)\.([0-9]+)\.([0-9]+)\z/);
    return @p ? ($p[0]+0, $p[1]+0, $p[2]+0) : ();
}

# Resolve the MAIN git repository root (Task 173, worktree-safe).
#
# `git rev-parse --show-toplevel` returns the *worktree* root when run inside a
# linked worktree, so anchoring canonical CWF state (task dirs, config, backlog)
# to it risks operating in a disposable tree (data-loss vector, Task 172).
# Instead derive the main tree from the common git dir: `--git-common-dir`
# resolves to the MAIN repo's `.git` even from a linked worktree, so its parent
# is the main worktree root. Fall back to `--show-toplevel` when the common dir
# is not a `.../.git` directory (e.g. submodule gitdirs under `.git/modules/`).
#
# The single-value output needs only chomp (no NUL/list parsing).
# `--path-format=absolute` must precede `--git-common-dir` and
# guarantees an absolute path, so stripping the literal `/.git` suffix is a
# well-defined parent derivation (no need for File::Spec canonicalisation).
#
# Returns: absolute path string, or undef if not inside a git repo.
# The answer is kept for the process, by the directory asked about and every
# variable that moves git's search: where a directory's repository is does not
# change under a running command. A fallback taken because the first call failed
# is not kept, nor is "no repository".
my %GIT_ROOT;
sub find_git_root {
    my ($dir) = @_;                           # optional: resolve from $dir, not the cwd
    my $abs = defined $dir ? File::Spec->rel2abs($dir) : Cwd::getcwd();
    my $key = defined $abs ? join("\0", $abs, map { defined $ENV{$_} ? "=$ENV{$_}" : '' }
        @CWF::Common::GIT_LOCATION_VARS, qw(GIT_CEILING_DIRECTORIES GIT_DISCOVERY_ACROSS_FILESYSTEM)) : undef;
    return $GIT_ROOT{$key} if defined $key && defined $GIT_ROOT{$key};
    my %opt = (stderr => 'discard', (defined $dir ? (chdir => $dir) : ()));
    my ($common, $code) = capture_git({ %opt },
        'rev-parse', '--path-format=absolute', '--git-common-dir');
    $common = '' if $code != 0;
    chomp $common;
    $common =~ s{/+$}{};                      # normalise trailing slash before matching
    if (length $common && $common =~ s{/\.git$}{} && length $common) {
        $GIT_ROOT{$key} = $common if defined $key;
        return $common;                       # parent of the common .git dir == main root
    }
    my ($root) = capture_git({ %opt }, 'rev-parse', '--show-toplevel');
    $root //= '';
    chomp $root;
    return undef unless length $root;
    $GIT_ROOT{$key} = $root if defined $key && $code == 0;
    return $root;
}

# Derive the canonical per-project scratch PARENT directory (Task 206, 215, 229).
#
# Pure string derivation with NO filesystem work — the context-inject hook calls
# it every turn. The base is $SCRATCH_BASE (the EUID-derived per-uid session temp);
# $TMPDIR is NOT consulted, so the parent is identical across every process context
# (unsandboxed hook, sandboxed Bash tool, off-sandbox fallback). This eliminates
# both the path-doubling and the hook/writer path divergence of Task 229, and it
# removes the $TMPDIR-injection surface entirely. Mirrors the dashified-root form
# in .cwf/docs/conventions/tmp-paths.md.
#
# Optional $root lets a caller that has already resolved the main root (e.g. the
# hook, which needs it for the project_root line too) pass it in, so the whole
# turn costs a single `git rev-parse` (NFR1). Omit it and the root is resolved
# here.
#
# Returns: ($parent, undef) on success, or (undef, 'not_a_repo') outside a repo.
sub scratch_parent {
    my ($root) = @_;
    $root = find_git_root() unless defined $root && length $root;
    return (undef, 'not_a_repo') unless defined $root && length $root;
    (my $dashed = $root) =~ s{/}{-}g;   # absolute path => canonical leading-dash form
    return ("$SCRATCH_BASE/cwf${dashed}", undef);   # $TMPDIR not read (mode-invariant)
}

# The harness's project-directory name: every non-alphanumeric character
# becomes '-'. Not scratch_parent's encoding, which maps only '/': the two differ
# for a path holding '.', '_' or any other non-alphanumeric character.
sub encode_project_dir {
    my ($path) = @_;
    return $path =~ s/[^A-Za-z0-9]/-/gr;
}

# Derive AND create the per-task scratch directory (Task 206, 229), with the
# tmp-paths symlink-attack defences. Used by writers (e.g.
# security-review-changeset); the hook uses scratch_parent() (no filesystem).
#
# Validates $num against the anchored task-number pattern BEFORE any filesystem
# work (rejects `..`, empty/`.` components, `/`, shell metacharacters; leading
# zeros accepted). Then runs the mkdir-then-lstat-recheck triad TWICE — once for
# the intermediate $SCRATCH_BASE, then for the cwf<dashed> parent — in that order
# (Task 229). The base triad MUST complete before the parent mkdir: since
# $SCRATCH_BASE now names a new intermediate level under world-writable /tmp, a
# symlinked base must be rejected before any mkdir descends through it. Then mkdir
# the leaf at 0700. Deliberately NO chmod-clamp — never auto-chmod a foreign or
# wrong-mode dir (surface, never smooth; design D2).
#
# Returns: ($path, undef) on success, or (undef, $kind) where
# $kind ∈ {not_a_repo, bad_num, symlink_parent, mkdir_failed}.
sub scratch_dir {
    my ($num) = @_;
    # Anchored \A…\z (not ^…$) + /aa: reject a trailing newline and any
    # non-ASCII digit before any filesystem work (mirrors CWF::TaskPath::validate).
    return (undef, 'bad_num') unless defined $num && $num =~ /\A$SCRATCH_TASK_NUM\z/;
    # The base-before-parent triad lives in _scratch_levels (Task 273), shared
    # with the marker and ledger readers, which need the same ordering with
    # creation OFF. Two copies of it would be two chances to get the order wrong.
    my ($parent, $err) = _scratch_levels(create => 1);
    return (undef, $err) unless defined $parent;
    my $scratch = "$parent/task-$num";
    unless (-d $scratch) {
        mkdir($scratch, 0700) or return (undef, 'mkdir_failed');
    }
    return ($scratch, undef);
}

# A cause-naming diagnostic sentence for the fail-closed $kind values that stem
# from an unusable scratch BASE (Task 229) — so every scratch_dir caller can emit
# the same actionable hint instead of a bare kind token. Returns '' for kinds that
# are not base-related (bad_num, not_a_repo) and for anything unrecognised, so a
# caller can append it unconditionally and get a clean line when there is no hint.
sub scratch_fail_hint {
    my ($kind) = @_;
    return '' unless defined $kind;
    if ($kind eq 'mkdir_failed') {
        return "the scratch base $SCRATCH_BASE is not writable — expected on a "
             . "non-Linux (e.g. macOS Seatbelt) sandbox, where the writable temp "
             . "is elsewhere; see .cwf/docs/conventions/tmp-paths.md";
    }
    if ($kind eq 'symlink_parent') {
        return "a symlink was found at the scratch base $SCRATCH_BASE or its "
             . "cwf<root> parent — refusing to write through it (surface, never smooth)";
    }
    return '';
}

# Positive containment assertion: does $path resolve INSIDE $base?
#
# Resolves both with Cwd::abs_path (which follows every symlink in the path,
# including intermediate directories — the case a leaf-only check misses) and
# asserts descendancy by prefix. Stated as a whitelist rather than a reject-list
# of `..`/symlink cases, so it does not depend on having enumerated every escape.
#
# Caller owns policy: this returns a boolean and NEVER dies or warns, so a
# library consumer can report-and-skip (alignment-resolve) or abort (a deleter)
# as its own contract requires. An unresolvable path — nonexistent, dangling
# symlink, or a component that cannot be traversed — is NOT contained: absence
# of proof is treated as failure, not as permission.
#
# Args: $path, $base
# Returns: 1 if $path resolves to $base or a descendant of it, 0 otherwise.
sub path_contained {
    my ($path, $base) = @_;
    return 0 unless defined $path && length $path && defined $base && length $base;
    require Cwd;
    my $rp = Cwd::abs_path($path);
    my $rb = Cwd::abs_path($base);
    return 0 unless defined $rp && defined $rb;
    $rb =~ s{/+$}{};
    return ($rp eq $rb || index($rp, "$rb/") == 0) ? 1 : 0;
}

# owned_and_private($path, $want_dir) -> bool. True iff $path is a non-symlink of
# the expected type, owned by THIS euid, carrying no group or other permission
# bits. Anything else -> false, and each caller decides what false means.
#
# Lives here, beside path_contained and scratch_dir, because it is a
# domain-neutral filesystem predicate with no tool-check semantics — it was
# briefly put in CWF::ToolCheck, whose header declares that module holds policy
# with NO I/O, which an lstat falsifies.
#
# WHY THIS EXISTS, given that tmp-paths.md rejects "a TOCTOU stat masquerading as
# the boundary" — and an earlier revision of the payload-capture hook cited that
# rule to leave the check out. The rule is about the ORDINARY state-dir case,
# whose content is opaque 64-hex command hashes and whose containment really is
# the atomic 0700 create plus the fail-closed write. Its callers invert that:
# the capture sink holds every Bash command the user ran, credentials included,
# at a fully predictable repo-derived path in a world-writable /tmp, where two
# gaps remain — the state dir may ALREADY exist, created by another local uid
# with permissive modes, so `mkdir ... unless -d` never fires and the
# best-effort chmod fails silently; and the sink may already exist as a regular
# file owned by another uid, which O_NOFOLLOW does not catch because it is not a
# symlink.
#
# So this is not the boundary and is not offered as one — the atomic create and
# the fail-closed write still are. It is a second gate on the paths where the
# cost of being wrong is disclosing credentials. Callers check before every use
# and never cache, so it is also not a check-once-use-later race.
#
# NOT SUITABLE FOR $HOME OR ANY PATH THE PROGRAM DID NOT CREATE. It rejects any
# group or other bit, and `HOME_MODE 0750` is a shipped system default, so
# applying it to $HOME rejects the majority of Linux hosts. Use it on components
# your own code created; check a system-provided directory on the write bits.
sub owned_and_private {
    my ($path, $want_dir) = @_;
    my @st = lstat($path);
    return 0 unless @st;
    my ($mode, $uid) = @st[2, 4];
    return 0 unless $uid == $>;                 # ours, not merely reachable
    return 0 if     ($mode & 07777) & 077;      # no group/other bits at all
    # Type from the mode bits rather than -d/-f, so a symlink (S_IFLNK) fails
    # both branches by construction instead of relying on a separate -l test
    # against a shared stat cache.
    my $type = $mode & 0170000;
    return $want_dir ? ($type == 0040000 ? 1 : 0)    # S_IFDIR
                     : ($type == 0100000 ? 1 : 0);   # S_IFREG
}

# Resolve the SHA of HEAD in the current git repository.
# Returns: 40-char lowercase hex string, or undef if HEAD cannot be resolved
# (not inside a repo, empty repo with no commits, git unavailable).
# git rev-parse outputs lowercase hex on all platforms, so the regex is anchored.
sub resolve_head_sha {
    my ($sha) = capture_git({ stderr => 'discard' }, 'rev-parse', 'HEAD');
    chomp $sha;
    return $sha =~ /^[0-9a-f]{40}$/ ? $sha : undef;
}

# json_text($data) -> a copy of $data for a JSON encoder, every string that is
# still bytes (an on-disk name, D3) decoded as UTF-8, so a name goes into the
# JSON as the text it spells. A name that is not valid UTF-8 dies naming it
# through display (A7), rather than emitting a substituted name that a program
# would then use. Characters, numbers and JSON booleans pass through.
sub json_text {
    my ($d) = @_;
    return { map { $_ => json_text($d->{$_}) } keys %$d } if ref $d eq 'HASH';
    return [ map { json_text($_) } @$d ]                   if ref $d eq 'ARRAY';
    return $d if ref $d || !defined $d || utf8::is_utf8($d) || $d !~ /[\x80-\xff]/;
    my $text = eval { decode_text($d, 'a name') };
    die "[CWF] ERROR: a name is not valid UTF-8: " . CWF::IO::display($d) . "\n" unless defined $text;
    return $text;
}

# capture_git(\%opt, @args) — CWF::IO::capture_cmd(\%opt, 'git', @args); its
# contract, the environment scrub included, is capture_cmd's. One thing is added
# (Task 335): each command below, all of which show a diff, gets git's default
# for submodules, so no ignore setting, tracked in .gitmodules or not, hides a
# change from a review or a gate. A caller's own --ignore-submodules comes later
# and wins. The command is the first argument that is not one of git's own
# options: one that takes its value as a separate word must be in the pattern.
my $GIT_VALUE_OPT = qr/\A(?:-[cC]|--(?:git-dir|work-tree|namespace|config-env|attr-source))\z/;
sub capture_git {
    my ($opt, @args) = @_;
    my $i = 0;
    while ($i < @args && $args[$i] =~ /\A-/) {
        $i += $args[$i] =~ $GIT_VALUE_OPT ? 2 : 1;
    }
    splice @args, $i + 1, 0, '--ignore-submodules=untracked'
        if $i < @args && $args[$i] =~ /\A(?:diff(?:-tree|-index|-files)?|log|show)\z/;
    return capture_cmd($opt, 'git', @args);
}

# The cause of a failed capture_git, from its three return values.
sub git_failed {
    my ($what, $code, $detail) = @_;
    return "could not run git ($detail)" if $code == -1;
    return 'git did not exit normally' . (defined $detail ? " (signal $detail)" : '')
        if $code == -2;
    return "git $what exited $code";
}

# status_records(\%capture_opts, \@git_prefix, $dir_rel) - every `git status`
# record under $dir_rel, ignored and untracked included: (\@records, undef), or
# (undef, $why, $first_line) when git fails. The caller's capture options (its
# chdir, its env) and git prefix (its --git-dir/--work-tree) are its own; stderr
# is always merged, so git's "could not open directory" warning, which exits 0,
# arrives as a record the caller must refuse. A rename or copy record carries
# its source in the next NUL field; the two stay one record, joined by a NUL.
# $submodules is git's --ignore-submodules value, `none` unless given. `dirty`
# is for a repository that is not trusted: git then compares a submodule's
# recorded commit and never runs inside it, under its own config (Task 343).
sub status_records {
    my ($capture_opts, $git_prefix, $dir_rel, $submodules) = @_;
    # No index lock: a read must not make a git command running beside it fail.
    my ($out, $code, $detail) = capture_git(
        { env => { GIT_OPTIONAL_LOCKS => 0 }, %$capture_opts, stderr => 'merge' }, @$git_prefix,
        '--literal-pathspecs', 'status', '--porcelain=v1', '-z', '--ignored',
        '--untracked-files=all', '--ignore-submodules=' . ($submodules // 'none'), '--', $dir_rel);
    return (undef, git_failed('status', $code, $detail), ($out =~ /\A([^\n]*)/)[0]) if $code;
    my @fields = split /\0/, $out;
    my @records;
    while (@fields) {
        my $r = shift @fields;
        $r .= "\0" . shift @fields if $r =~ /\A(?:[RC].|.[RC]) / && @fields;
        push @records, $r;
    }
    return (\@records, undef);
}

# One status_records record as ($xy, $path), or the empty list when it is not
# exactly one porcelain record (a merged git warning, a newline in a name): the
# caller refuses that, never reads it as clean. A rename's source is dropped.
sub status_record_fields {
    my ($record) = @_;
    return $record =~ /\A(..) ([^\0\n]+)(?:\0[^\0\n]*)?\z/s ? ($1, $2) : ();
}

# Paths per git call, so no argument list outgrows the limit: 200 paths at a
# 4 KiB PATH_MAX stay inside the 1 MiB ARG_MAX of macOS, the smallest we run on.
my $ARGV_BATCH = 200;

# Of @$paths (relative to $root), those whose bytes on disk differ from their
# blob at $commit (default HEAD), or that are absent, not a regular file, or not
# a regular file there:
# ({ path => 1 }, undef), or (undef, $why). It hashes the bytes, because a
# `git status` trusts the stat cache, which an index flag (skip-worktree,
# assume-unchanged), core.checkStat, core.trustctime or an fsmonitor can mute.
# The same rule as security-review-changeset's staged_as_on_disk.
sub paths_differing_from_head {
    my ($root, $git_prefix, $paths, $commit) = @_;
    my @git = ({ chdir => $root, stderr => 'discard' }, @$git_prefix, '--literal-pathspecs');
    my (%differs, %blob);
    my @rest = @$paths;
    while (my @batch = splice @rest, 0, $ARGV_BATCH) {
        my ($tree, $tc, $td) = capture_git(@git, 'ls-tree', '-z', $commit // 'HEAD', '--', @batch);
        return (undef, git_failed('ls-tree', $tc, $td)) if $tc;
        for my $r (grep { length } split /\0/, $tree) {
            my ($mode, $type, $sha, $path) = $r =~ /\A(\d+) (\w+) ([0-9a-f]+)\t(.+)\z/s
                or return (undef, 'git ls-tree output unreadable');
            $blob{$path} = $sha if $type eq 'blob' && ($mode eq '100644' || $mode eq '100755');
        }
        # One lstat per path, so each lands in exactly one of the two sets.
        my @regular;
        for my $path (@batch) {
            if (defined $blob{$path} && lstat "$root/$path" && -f _) { push @regular, $path }
            else                                                     { $differs{$path} = 1 }
        }
        next unless @regular;
        my ($out, $hc, $hd) = capture_git(@git, 'hash-object', '--no-filters', '--', @regular);
        return (undef, git_failed('hash-object', $hc, $hd)) if $hc;
        my @sha = $out =~ /^([0-9a-f]{40,64})$/mg;
        return (undef, 'git hash-object output unreadable') unless @sha == @regular;
        for my $i (0 .. $#regular) {
            $differs{ $regular[$i] } = 1 if $sha[$i] ne $blob{ $regular[$i] };
        }
    }
    return (\%differs, undef);
}

# What a pre-squash guard does with one status_records record: 'ignored' (`!!`,
# reported), 'device' (an untracked character or block device: the sandbox's
# placeholder mounts, skipped), else 'refuse' — every change, every other
# untracked entry, and any merged git warning. $mode is the entry's lstat mode,
# taken by the caller, so a symlink to a device is a symlink, and refused.
#
# The exact porcelain shape, not a two-character prefix: a merged warning that
# landed inside an `!!` or `??` field carries a newline, and is refused.
sub status_record_class {
    my ($record, $mode) = @_;
    return 'refuse' unless $record =~ /\A(!!|\?\?) [^\0\n]+\z/;
    return 'ignored' if $1 eq '!!';
    require Fcntl;
    return 'device' if defined $mode && (Fcntl::S_ISCHR($mode) || Fcntl::S_ISBLK($mode));
    return 'refuse';
}

# Config-derived text, made safe to echo: a refusal is read by an agent, and a
# value that failed validation is exactly the one that may carry control bytes.
# Every byte outside printable ASCII is escaped, C1 controls included, and so
# are ' and \, so a value cannot close the quotes a message puts round it or
# forge an escape. No length cap: callers echo config values, not free text.
sub printable {
    my ($s) = @_;
    $s =~ s/([^\x20-\x7e]|['\\])/sprintf('\\x{%x}', ord $1)/ge;
    return $s;
}

# The variables that point git at a repository, an index, or refs and objects
# other than those discovery finds from a directory. Removed (capture_git's
# `unset`, or `delete local`) for every call that must answer about one
# directory's own repository, because an inherited value would answer for
# another. Full isolation also needs CWF::IO's environment scrub (applied by
# capture_cmd, so by capture_git) and, for history, pinned_git's flags:
#   GIT_DIR, GIT_WORK_TREE        the repository and its work tree
#   GIT_INDEX_FILE                the index (staged content)
#   GIT_COMMON_DIR                refs and objects, honoured even under discovery
#   GIT_OBJECT_DIRECTORY,
#   GIT_ALTERNATE_OBJECT_DIRECTORIES  where objects are read from
our @GIT_LOCATION_VARS = qw(GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
                           GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES);

# pinned_git($git_root, @args) - capture_git, run so that git reports history as
# committed. Returns ($out, $code), capture_git's contract. From $git_root,
# stderr discarded, with --no-replace-objects and --literal-pathspecs. Usually
# the git root; any directory of the work tree works, and pathspecs are then
# relative to it (CWF::TaskState::known_to_git asks from a task directory).
#
# Three ways to change the history git reports without a commit, all closed
# here: `git replace` (--no-replace-objects), a grafts file on disk or named by
# GIT_GRAFT_FILE (pointed at /dev/null, which also neutralises
# .git/info/grafts), and GIT_SHALLOW_FILE (removed, so only the repository's own
# .git/shallow can make it shallow, which CWF::PhaseSetHistory reports).
sub pinned_git {
    my ($git_root, @args) = @_;
    delete local $ENV{GIT_SHALLOW_FILE};
    return capture_git({ chdir => $git_root, stderr => 'discard',
                         env => { GIT_GRAFT_FILE => '/dev/null' } },
                       '--no-replace-objects', '--literal-pathspecs', @args);
}

# isolated_git_opts($git_root) - capture_git options for comparing objects of
# the repository at $git_root with none of its settings: (\%opt, undef), or
# (undef, $why). Git takes a file for binary, and shows nothing of it, from an
# attribute or core.bigFileThreshold as well as from its content, and a
# replacement object swaps the content; with no setting to read, only the real
# content decides (Task 345).
#
# git runs in, and on, an empty bare git directory under the current repository's
# scratch directory (never $TMPDIR), removed at exit, which borrows the
# repository's objects. It is written by hand because `git init`
# copies a template in, and a template can hold attributes. `bare` matters: a
# git directory that is not bare takes the cwd for a work tree and reads its
# .gitattributes. EVERY inherited GIT_ variable goes, not a list of the harmful
# ones: GIT_ATTR_SOURCE is one, and the next git may add another. The location
# variables are named as well, for a caller that sets one after this call.
#
# The directory has no refs, so name commits by id, HEAD included.
sub isolated_git_opts {
    my ($git_root) = @_;
    my ($objects, $code, $detail) = capture_git(
        { chdir => $git_root, stderr => 'discard', unset => \@GIT_LOCATION_VARS },
        'rev-parse', '--path-format=absolute', '--git-path', 'objects');
    return (undef, git_failed('rev-parse', $code, $detail)) if $code;
    chomp $objects;
    return (undef, 'git did not name an absolute object directory') unless $objects =~ m{\A/[^\n]*\z};
    my ($parent, $kind) = _scratch_levels(create => 1);
    return (undef, "scratch unavailable ($kind)") unless defined $parent;
    require File::Temp;
    my $dir = eval {
        my $d = File::Temp::tempdir('compare-XXXXXXXX', DIR => $parent, CLEANUP => 1);
        CWF::IO::write_bytes("$d/config", "[core]\n\trepositoryformatversion = 0\n\tbare = true\n", mode => 0600);
        CWF::IO::write_bytes("$d/HEAD", "ref: refs/heads/none\n", mode => 0600);
        for my $sub (qw(refs info)) { mkdir "$d/$sub", 0700 or die "mkdir $sub: $!\n" }
        $d;
    };
    return (undef, 'cannot write a temporary git directory: ' . ("$@" =~ s/\s+\z//r)) unless defined $dir;
    return ({ chdir => $dir,
              unset => [ @GIT_LOCATION_VARS, grep { /\AGIT_/ } keys %ENV ],
              env   => { GIT_DIR => $dir, GIT_OBJECT_DIRECTORY => $objects, HOME => $dir, XDG_CONFIG_HOME => $dir,
                         GIT_CONFIG_NOSYSTEM => 1, GIT_ATTR_NOSYSTEM => 1 } }, undef);
}

# mark_text_paths(\%opt, $git_root, @paths) - carry over, into the directory of
# isolated_git_opts' \%opt, the one attribute that shows more: a path the
# repository marks `diff` is text whatever its bytes, which is how a project
# has its UTF-16 files reviewed. @paths are bytes, relative to $git_root.
# Returns undef, or why it failed. Every later call with \%opt sees the marks.
sub mark_text_paths {
    my ($opt, $git_root, @paths) = @_;
    while (my @batch = splice @paths, 0, $ARGV_BATCH) {
        my ($out, $code, $detail) = capture_git(
            { chdir => $git_root, stderr => 'discard', unset => \@GIT_LOCATION_VARS },
            'check-attr', '-z', 'diff', '--', @batch);
        return git_failed('check-attr', $code, $detail) if $code;
        my @f = split /\0/, $out;
        while (my ($path, undef, $value) = splice @f, 0, 3) {
            next unless $value eq 'set';
            # A quoted attributes pattern: glob characters are escaped for the
            # match, then the quoting's own, and every other byte is octal, so
            # append_text has nothing to encode or escape.
            $path =~ s/([\\*?\[])/\\$1/g;
            $path =~ s/([\\"])/\\$1/g;
            $path =~ s/([^\x20-\x7e])/sprintf '\\%03o', ord $1/ge;
            my ($ok, $why) = append_text("$opt->{chdir}/info/attributes", qq{"/$path" diff}, create => 1);
            return "info/attributes: $why" unless $ok;
        }
    }
    return undef;
}

# head_commit($git_root) - the 40-hex HEAD commit, or undef (unborn, unreadable).
# The one reading of HEAD that a round records and the round-limit decision
# compares (Task 305): pinned_git, with the git location variables dropped, so
# both sides mean the same commit of the same repository.
sub head_commit {
    my ($git_root) = @_;
    delete local @ENV{@GIT_LOCATION_VARS};
    my ($sha, $code) = pinned_git($git_root, 'rev-parse', '--verify', '-q', 'HEAD^{commit}');
    chomp $sha;
    return $code == 0 && $sha =~ /\A[0-9a-f]{40}\z/ ? $sha : undef;
}

# Generate a slug from a free-text description.
#
# Algorithm: lowercase, drop non-alphanumeric (preserving spaces and hyphens),
# collapse whitespace runs into single hyphens, collapse hyphen runs into
# single hyphens, strip leading/trailing hyphens.
#
# SHARED OWNERSHIP: this function is invoked by both `template-copier-v2.1`
# (during task creation, to slug the user-supplied task description) and by
# `backlog-manager` (to derive a stable identifier for BACKLOG entries from
# their title). Changes MUST preserve idempotency across both contexts —
# `cwf-new-task` slugging a title and `backlog-manager modify --id=<slug>`
# matching against that title MUST produce the same slug.
#
# Args: $description (string)
# Returns: slug string (may be empty if input contains no alphanumerics)
sub generate_slug {
    my ($description) = @_;

    # Lowercase
    $description = lc($description);

    # Remove special characters (keep alphanumeric, spaces, hyphens)
    $description =~ s/[^a-z0-9 -]//g;

    # Replace spaces with hyphens
    $description =~ s/ +/-/g;

    # Collapse consecutive hyphens
    $description =~ s/-+/-/g;

    # Strip leading/trailing hyphens so "---foo---" becomes "foo".
    $description =~ s/^-+//;
    $description =~ s/-+$//;

    return $description;
}

# Compare two version strings numerically component-by-component
# Args: $a, $b (version strings; leading 'v' stripped if present)
# Returns: -1 / 0 / +1 (suitable for sort)
sub version_cmp {
    my ($a, $b) = @_;
    (my $va = $a) =~ s/^v//;
    (my $vb = $b) =~ s/^v//;

    my @pa = split /\./, $va;
    my @pb = split /\./, $vb;

    my $len = @pa > @pb ? scalar @pa : scalar @pb;
    for my $i (0 .. $len - 1) {
        my $na = $pa[$i] // 0;
        my $nb = $pb[$i] // 0;
        my $cmp = $na <=> $nb;
        return $cmp if $cmp;
    }
    return 0;
}

# --- Changeset-review reviewer roster and report paths (Task 239) -----------
#
# ONE owner for three facts that were previously re-derived at each site: which
# reviewers exist, how an agent_type maps to a reviewer name, and where that
# reviewer's report lands. Two hooks and the exec SKILLs all depend on these
# agreeing; when they were separate copies, widening one silently left the
# others behind.
#
# The roster is the authority. Validation is a HASH LOOKUP against it, never a
# pattern: the previous `\Acwf-([a-z-]+?)-reviewer-changeset\z` accepted
# `cwf-a-reviewer-changeset-reviewer-changeset` (the lazy quantifier lets the
# infix appear twice), and the captured name fed a filesystem path.
my @CHANGESET_REVIEWERS = qw(best-practice improvements misalignment privacy robustness security);
my %IS_CHANGESET_REVIEWER = map { $_ => 1 } @CHANGESET_REVIEWERS;

# The changeset-review reviewer names, in lexical order (the same order
# security-review-classify emits, so callers can compare listings directly).
sub changeset_reviewers { return @CHANGESET_REVIEWERS }

# Is $name one of the five reviewer names? Exact membership — no pattern, so
# `..`, `/`, an empty string and a doubled infix all fail by construction.
sub is_changeset_reviewer {
    my ($name) = @_;
    return 0 unless defined $name && !ref $name;
    return $IS_CHANGESET_REVIEWER{$name} ? 1 : 0;
}

# Map a subagent/agent type (`cwf-<reviewer>-reviewer-changeset`) to its bare
# reviewer name, or undef if it is not one of the five. Both hooks call this on
# harness-supplied input before any path is formed.
sub reviewer_from_agent_type {
    my ($type) = @_;
    return undef unless defined $type && !ref $type;
    return undef unless $type =~ /\Acwf-(.+)-reviewer-changeset\z/a;
    my $name = $1;
    return is_changeset_reviewer($name) ? $name : undef;
}

# Map a PLAN-family agent type (`cwf-plan-reviewer-<reviewer>`) to its bare
# reviewer name, or undef (Task 243, D7).
#
# A SECOND anchored grammar, not a widened one. The two families spell the same
# five names in opposite orders, so a single pattern loose enough to accept both
# would also accept `cwf-plan-reviewer-changeset` and `cwf-plan-reviewer-reviewer`
# — and the captured name feeds a filesystem path. Two exact patterns, each
# followed by the same roster lookup, cannot.
sub reviewer_from_plan_agent_type {
    my ($type) = @_;
    return undef unless defined $type && !ref $type;
    return undef unless $type =~ /\Acwf-plan-reviewer-(.+)\z/a;
    my $name = $1;
    return is_changeset_reviewer($name) ? $name : undef;
}

# Resolve any reviewer agent type to ($reviewer, $family), or () if it is
# neither family's. $family is 'changeset' or 'plan' and selects the run marker;
# the two families write to different marker files, so a caller that resolved the
# name but not the family could read the wrong run's task and phase.
sub reviewer_and_family_from_agent_type {
    my ($type) = @_;
    my $name = reviewer_from_agent_type($type);
    return ($name, 'changeset') if defined $name;
    $name = reviewer_from_plan_agent_type($type);
    return ($name, 'plan') if defined $name;
    return ();
}

# The one place the report filename is spelled. $reviewer MUST already have been
# validated (is_changeset_reviewer / reviewer_from_agent_type); this returns
# undef rather than forming a path from an unvalidated name, so a caller that
# forgets cannot silently write outside $dir.
sub review_report_path {
    my ($dir, $reviewer, $phase) = @_;
    return undef unless defined $dir && length $dir;
    return undef unless is_changeset_reviewer($reviewer);
    return undef unless defined $phase && $phase =~ /\A[a-z-]+\z/a;
    return "$dir/$reviewer-review-output-$phase.out";
}

# Append one diagnostic line to $file, creating it 0600 and refusing to follow a
# symlink. O_NONBLOCK and the regular-file test on the handle, so a FIFO planted
# at the path can neither hang the hook (no reader: the open fails ENXIO) nor
# take the line (a reader: refused before the write).
#
# FAILURE IS SWALLOWED BY DESIGN — a considered exception, not an oversight.
# Every caller is a hook on a fail-open path: a hook that dies while recording
# why it bailed would trap the subagent it was trying to let through, turning a
# diagnostic into an outage. The trace is best-effort; the fail-open invariant
# is not. A record whose failure matters uses append_record instead.
#
# Args: $file (absolute path), $line (text, no trailing newline needed)
# Returns: 1 if the line was written, 0 otherwise. Never dies, never warns.
sub append_diagnostic {
    my ($ok) = append_text($_[0], $_[1], create => 1);
    return $ok;
}

# Append one line to an EXISTING record (Task 281: the capture record), never
# creating it. Same open discipline as append_diagnostic.
#
# NOT CREATING IS THE POINT. The record is made (empty) only at a run boundary,
# so a record missing mid-run means something removed it — and recreating it
# here would hold this one line and none of the run's earlier ones, turning
# "provenance unknown" into false evidence that every earlier report is a plant.
#
# Returns (1, undef) / (0, $why), $why ∈ {absent, not-regular, unwritable} with
# the errno text appended for the last: the caller decides, and says why. In
# SCALAR context, the flag alone.
sub append_record {
    my ($ok, $why) = append_text($_[0], $_[1], create => 0);
    return wantarray ? ($ok, $why) : $ok;
}

# --- Run markers, run identity and the launch ledger (Task 273) -------------
#
# WHAT WAS WRONG. A run marker carried `task=` and `phase=` and nothing else,
# so every marker ever written for one task and phase was byte-identical. Three
# consequences followed from that single fact:
#
#   1. No lifetime. A marker left behind by an abandoned MAP stayed usable for
#      as long as the scratch parent survived, and the next reviewer stop that
#      happened along was captured under it.
#   2. No identity. A reviewer launched in run N that stops during run N+1 reads
#      whatever marker is current at STOP, so its stale report was written under
#      N+1's name — landing first and making the genuine report of run N+1 fail
#      the capture hook's monotonic gate as a non-upgrade (Task 239's straggler).
#   3. No way to date a report. The discovery scan could not tell a file written
#      this run from one left by the previous run.
#
# `run=<epoch>-<pid>-<8 hex>` fixes all three, and deliberately puts the run's
# start time INSIDE the identifier: a lifetime derived from the marker's own
# content survives a copy and a touch, neither of which an mtime does.
# The pid and the random tail make two runs starting in the same second
# distinguishable, which the epoch alone would not.
#
# THE LEDGER is what makes (2) detectable rather than merely describable. A
# stopping reviewer cannot be asked which run launched it — the stop payload
# carries no such field, and a token passed through the prompt would be
# reviewer-supplied, i.e. authored by the party under review. Instead a
# SubagentStart hook records `agent_id` → `run` at LAUNCH, and the stop looks
# its own `agent_id` up. That is why the ledger is COMPACTED and never truncated
# at a run boundary (see begin_review_run): wiping it there would erase the
# start-time record that is the only evidence a straggler is a straggler.
#
# EVERYTHING HERE TREATS ITS INPUT AS UNTRUSTED. Both files sit at predictable
# paths under a world-writable /tmp, and both decide where a report is written
# or whether a real verdict is refused. CWF writes them, which is not the same
# as CWF being the only thing that can.

# Per-family marker basename and the phases that family admits.
#
# INVARIANT: the two phase sets are PAIRWISE DISJOINT, and
# run_marker_family_for_phase depends on it — a phase appearing in both would
# make the family ambiguous, and the family selects which marker file is read.
# `implementation` (a plan type) and `implementation-exec` (a phase stem) are
# deliberately different strings for exactly this reason. Asserted by
# t/run-marker-contract.t rather than left as a comment.
#
# `record` is the family's capture record (Task 281): see capture_record_line.
# `lock` is the family's capture lock (Task 318): a capture holds it exclusive
# for its membership decision and write, the record step shared from classify to
# the round file, and capture-record compaction exclusive.
our %RUN_MARKER = (
    changeset => {
        basename => 'changeset-review-run',
        record   => 'review-capture-record-changeset',
        lock     => 'review-capture-changeset.lock',
        phases   => { map { $_ => 1 } qw(implementation-exec testing-exec retrospective) },
    },
    plan => {
        basename => 'plan-review-run',
        record   => 'review-capture-record-plan',
        lock     => 'review-capture-plan.lock',
        phases   => { map { $_ => 1 } qw(requirements design implementation) },
    },
);

# One ledger for both families, not one each. An `agent_id` identifies a single
# subagent launch, so entries cannot collide across families; and compaction is
# by each entry's own run epoch, which is family-agnostic. Two files would need
# two sweeps and could disagree about which one holds a given id.
my $RUN_LEDGER_BASENAME = 'review-run-ledger';
# The ledger's lock (Task 318): the launch hook appends under it shared,
# compaction rewrites under it exclusive.
my $RUN_LEDGER_LOCK_BASENAME = 'review-ledger.lock';

# The JOIN LIMIT, in seconds (Task 318): how old a marker may be for a reviewer
# with no ledger entry to join its run. It is not a capture lifetime: a ledgered
# reviewer belongs to the run its entry names however long it runs, and every
# reader past the launch reads the marker with `ttl => 'exempt'`.
#
# What it still bounds is the unledgered case (Task 273): a stale marker left by
# an earlier session must not adopt a report nobody launched into it. Two hours
# is beyond any observed launch-to-hand-back gap for a reviewer whose launch the
# ledger missed, and far short of "yesterday's marker is fine".
use constant RUN_MARKER_TTL => 7200;

# How long run state is kept, in seconds (Task 318): ledger lines, capture-record
# lines and run directories (archived markers and held reports) are dropped by
# the run boundary once their run id's epoch is older than this, never sooner.
# Assumption: the longest realistic gap between a round and its refresh is a
# weekend away from a session; past that, a new round is the cheaper recovery.
use constant REVIEW_RETENTION => 72 * 60 * 60;

# Largest scratch-parent record (the ledger, a capture record) this will read.
# Compaction is by retention, not by run, so the bound must hold three days of
# lines: about 15 rounds a day x 6 lenses x 2 capture lines x 3 days is ~540
# lines of at most ~140 bytes, ~76 KiB. 256 KiB is over 3x that. Past it the
# reader refuses `oversize`: the ledger fails open, the record reads as
# provenance unknown, and compaction logs the size rather than drop a young line.
our $RECORD_MAX_BYTES = 256 * 1024;

# A run id: `<epoch>-<pid>-<8 hex>`. Anchored \A…\z (not ^…$, which would admit
# a trailing newline) under /aa (so a non-ASCII digit cannot pass for a digit).
my $RUN_ID_RE = qr/\A([0-9]+)-[0-9]+-[0-9a-f]{8}\z/aa;

# An agent id, as supplied by the harness. Validated by RULE at both the write
# and the lookup, never compared as arbitrary bytes: the value arrives in a hook
# payload, is written into a line-oriented file, and then decides whether a real
# verdict is refused. An id carrying a newline or a space would forge a second
# entry.
my $AGENT_ID_RE = qr/\A[A-Za-z0-9_.-]{1,128}\z/aa;

# The reviewed-bytes identity carried by a marker: a full 40-hex object name.
# Full width, not the 12 the run key uses — the marker is the record of WHAT was
# reviewed, and a truncated identity there could not be checked against anything.
#
# EXPORTED, beside $RUN_KEY_RE and for the same reason: the two callers that
# supply `rev` need to know what a well-formed one is, and a validator private to
# this file while its producers spell the literal out again is precisely the
# drift the run-key comment below condemns.
our $REV_RE = qr/\A[0-9a-f]{40}\z/aa;

# A run key: `<rev12>-<epoch>`, the name of a preserved round's directory.
#
# The composer and the recogniser live in one file DELIBERATELY. This pattern
# spent Tasks 269-273 private to plan-round-resolve, which was tolerable while
# that script was the only thing that read a key and nothing composed one. Both
# halves now have two callers each (the preserve helper writes, the closure gate
# and the resolver read), and a producer in a library with its validator private
# to a script is the drift that a "must not change" constraint cannot prevent.
#
# The trailing `-[0-9]+` is required of a composed key and optional to the
# recogniser: keys written before Task 274 are a bare rev12, and refusing them
# would make every previous round unresolvable.
# The two review families, in one place. Both the path composer below and the
# closure gate's scoping pattern enumerate them; a second copy of a two-element
# enum is still a second copy, and this one names directories.
our @REVIEW_FAMILIES = qw(changeset plan);

# Split into an UNANCHORED atom and the anchored recogniser built from it, so a
# third reader that must match the key mid-path — the closure gate's scoping
# pattern in CWF::TaskState — interpolates this definition instead of respelling
# it. `\A…\z` cannot be interpolated mid-pattern, and that constraint was quietly
# turning "one home for the grammar" back into three.
our $RUN_KEY_ATOM = qr/[0-9a-f]{12}(?:-[0-9]+)?/aa;
our $RUN_KEY_RE   = qr/\A$RUN_KEY_ATOM\z/aa;

# A Claude Code session id (a lower-case 8-4-4-4-12 UUID) and a tool-use id
# (`toolu_` plus base62 in practice). Both are written into a sealed owner
# record and into a transcript path, so each must match whole: no separator,
# newline or fence character can pass (Task 319).
our $SESSION_ID_RE  = qr/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/aa;
our $TOOL_USE_ID_RE = qr/\A[A-Za-z0-9_]{1,128}\z/aa;

# shell_quote($s) — $s single-quoted for a POSIX shell, for a command printed
# for a person to run.
sub shell_quote {
    my ($s) = @_;
    return "'" . ($s =~ s/'/'\\''/gr) . "'";
}

# The --co-developed-by value, shared by cwf-checkpoint-commit and cwf-seal.
# It lands verbatim in a trailer, so an allowlist (\A…\z, /aa) keeps out
# newlines, a forged second trailer and shell metacharacters by construction.
our $ATTR_FORM = "--co-developed-by='<AI-Model-Name> <model-id>'";
sub attribution_ok {
    my ($a) = @_;
    return defined $a && length $a <= 100
        && $a =~ /\A[A-Za-z0-9._()-]+(?: [A-Za-z0-9._()-]+)* [A-Za-z0-9][A-Za-z0-9._:@\[\]-]*\z/aa;
}

# A commit message in a private temp file (removed at exit), encoded once so
# the privacy check reads the bytes git will commit. Dies on a write failure.
sub message_file {
    my ($msg) = @_;
    require File::Temp;
    my $path = File::Temp::tempdir(CLEANUP => 1) . '/message';
    CWF::IO::write_bytes($path, CWF::IO::encode_text($msg, 'the commit message'), mode => 0600);
    return $path;
}

# cwf-privacy-check on the staged changes and the message (Task 317): (0), or
# (5, $why) for a finding, or (1, $why) when the check is broken, could not
# run or was killed. Covers installs without CwF's hook parts.
sub privacy_check {
    my ($bin, $msg_file) = @_;
    my $check = "$bin/cwf-privacy-check";
    for my $mode ('--staged', "--message=$msg_file") {
        my $rc = system({ $check } $check, $mode);
        next if $rc == 0;
        return (5, 'the privacy check refused (see above)')
            if $rc > 0 && ($rc & 127) == 0 && $rc >> 8 == 1;
        return (1, 'the privacy check ' . ($rc == -1 ? "could not be run ($!)"
                 : $rc & 127 ? 'was killed by signal ' . ($rc & 127)
                 : 'is broken (exit ' . ($rc >> 8) . ', see above)'));
    }
    return (0);
}

# The one place the PRESERVED report's path is spelled — the destination twin of
# review_report_path, which spells the scratch-side source.
#
# One definition because there are two parties: review-report-preserve writes
# these paths and plan-round-resolve reads them back, and two independent
# compositions of one layout is the drift $RUN_KEY_RE was relocated to prevent.
# The closure gate's scoping pattern is a third reader, and it is deliberately a
# pattern rather than a call — it judges a path someone else wrote.
#
# $family is 'changeset' or 'plan'; $phase is the phase stem or plan type.
# Returns undef rather than forming a path from an unvalidated component, so a
# caller that forgets to validate cannot write outside the task directory.
sub preserved_report_path {
    my ($task_dir, $family, $phase, $key, $lens) = @_;
    return undef unless is_changeset_reviewer($lens);
    my $run = preserved_run_path($task_dir, family => $family, phase => $phase, key => $key);
    return defined $run ? "$run/$lens.md" : undef;
}

# The run directory those reports sit in, and the round's `round` file beside
# them (Task 302.2): the two other paths in the same layout, spelled here so the
# layout keeps one home. Named arguments because three adjacent strings are
# exactly where a positional slip forms a valid path to the wrong place.
sub preserved_run_path {
    my ($task_dir, %opt) = @_;
    return undef unless defined $task_dir && length $task_dir && exists $opt{key};
    my $rel = preserved_rel(%opt);
    return defined $rel ? "$task_dir/$rel" : undef;
}

# The same layout below the task directory, for a reader that walks to it rather
# than opening a path: `<family>-reviews/<phase>/<key>`, or the phase directory
# the run directories sit in when `key` is not passed at all.
#
# With no `phase` at all, the family's own directory (Task 302.3).
sub preserved_rel {
    my (%opt) = @_;
    my ($family, $phase, $key) = @opt{qw(family phase key)};
    return undef unless defined $family && grep { $_ eq $family } @REVIEW_FAMILIES;
    unless (exists $opt{phase}) {
        return undef if exists $opt{key};
        return "$family-reviews";
    }
    return undef unless defined $phase && $phase =~ /\A[a-z-]+\z/a;
    return undef if exists $opt{key} && !(defined $key && $key =~ $RUN_KEY_RE);
    return join '/', "$family-reviews", $phase, (exists $opt{key} ? $key : ());
}

sub round_file_path {
    my $run = preserved_run_path(@_);
    return defined $run ? "$run/round" : undef;
}

# The same layout read back: a preserved report's path below its task directory,
# `<family>-reviews/<phase>/<run-key>/<lens>.md`, the shape both `Report:` pointer
# checks in CWF::TaskState match. Unanchored at its head so a caller can prefix it.
our $REPORT_TAIL_RE = do {
    my $family = join '|', map { quotemeta } @REVIEW_FAMILIES;
    qr{(?<family>$family)-reviews/[a-z-]+/(?<key>$RUN_KEY_ATOM)/[a-z-]+\.md\z};
};

# The verdict tokens a `cwf-review` block may carry, the classifier's set
# (CWF::SecurityReview builds its own from this). A `round` record's lens states
# are these plus review-report-preserve's `capture-absent` for a launched lens
# that produced nothing: the one set the round writer and its reader both accept.
our @REVIEW_STATES     = ('no findings', 'findings', 'error');
our @ROUND_LENS_STATES = (@REVIEW_STATES, 'capture-absent');

# A lens section's record lines as their readers take them: security-review-
# changeset's verdict reader, and CWF::TaskState's state reader and its
# review-record mask, which must hide exactly the lines those readers parse.
our $STATE_LINE_RE   = qr/^\*\*State\*\*:\s*(.+?)\s*$/;
our $SUMMARY_LINE_RE = qr/^Summary:\s*(.+?)\s*$/;
our $REPORT_LINE_RE  = qr/^Report:\s*`(.+?)`\s*$/;

# What the review-record mask may hide of a free-text record line (Task 302.4):
# at most this many octets, with no fence and no comment opener. A line outside
# that form stays in the masked hash, so a post-round edit hidden in it refuses.
# Not security-review-changeset's $SUMMARY_MAX (200 characters): that cap bounds
# what a later changeset carries forward; this one bounds what the mask may hide.
our $MASKED_FREE_TEXT_MAX = 500;
sub masked_free_text_ok {
    my ($text) = @_;
    return 0 unless defined $text;
    # A predicate: an unencodable string is not admissible, and never a die.
    if (utf8::is_utf8($text)) {
        $text = eval { encode_text($text, 'free text') };
        return 0 unless defined $text;
    }
    return length($text) <= $MASKED_FREE_TEXT_MAX && $text !~ /```|<!--/;
}

# The one rule for free text a review block may carry and the mask may hide
# (Task 303.1.1): DECODED characters, no line break, nothing invisible, reordering
# or unassigned, and masked_free_text_ok's form. The writer and the mask both call
# it, so the mask never hides a line the writer would refuse.
sub record_free_text_ok {
    my ($chars) = @_;
    return defined $chars && $chars !~ $LINE_BREAKING && $chars !~ $INVISIBLE_OR_UNASSIGNED
        && masked_free_text_ok($chars) ? 1 : 0;
}

# A `Report:` line in the one form the mask hides: a backticked repo-relative
# path of path-safe characters, at most 300 octets, ending in $REPORT_TAIL_RE.
sub masked_report_ok {
    my ($line) = @_;
    return 0 unless defined $line
        && $line =~ m{\AReport: `([A-Za-z0-9._/-]{1,300})`\s*\z}a;
    my $path = $1;
    return 0 if $path =~ m{\A/|(?:\A|/)\.\.?(?:/|\z)};
    return $path =~ $REPORT_TAIL_RE ? 1 : 0;
}

# Compose a run key from a marker's rev and epoch.
# Returns: ($key, undef) / (undef, $reason), $reason ∈ {bad_rev, bad_epoch}.
sub run_key {
    my ($rev, $epoch) = @_;
    return wantarray ? (undef, 'bad_rev') : undef
        unless defined $rev && !ref $rev && $rev =~ $REV_RE;
    return wantarray ? (undef, 'bad_epoch') : undef
        unless defined $epoch && !ref $epoch && $epoch =~ /\A[0-9]+\z/aa;
    my $key = substr($rev, 0, 12) . "-$epoch";
    # Assert against the recogniser rather than trusting the composition: the two
    # being in one file is what makes this cheap, and it is the whole reason for
    # moving them here.
    return wantarray ? (undef, 'bad_rev') : undef unless $key =~ $RUN_KEY_RE;
    return wantarray ? ($key, undef) : $key;
}

# run_key's inverse for the epoch: the number after the dash, or undef for a key
# the recogniser refuses or a pre-Task-274 bare rev12, which carries none.
sub run_key_epoch {
    my ($key) = @_;
    return undef unless defined $key && !ref $key && $key =~ $RUN_KEY_RE;
    return $key =~ /-([0-9]+)\z/a ? $1 + 0 : undef;
}

# A lens a phase recorded WITHOUT launching an agent (Task 302.2), and why: the
# closed reason set, each naming the one state its section must carry. The
# `--skipped` value of cwf-record-reviewers and the Task Reference line it
# writes share one grammar:
# `<lens>:<reason>[,<lens>:<reason>…]`.
#   no-applicable   best-practice-resolve matched nothing  => `no findings`
#   resolve-failed  the lens's resolver exited 1           => `error`
my %SKIP_REASON_STATE = ('no-applicable' => 'no findings', 'resolve-failed' => 'error');

sub skip_reason_state {
    my ($reason) = @_;
    return defined $reason ? $SKIP_REASON_STATE{$reason} : undef;
}

# Only a lens a RESOLVER decides may be recorded without an agent, and only for
# the reasons its resolver can give: best-practice-resolve matches nothing or
# fails; alignment-resolve can only fail, since a zero-entry alignment set still
# launches the misalignment reviewer. Every other lens — security above all, the
# blocking one with no resolver — is decided by a reviewer or not at all, so a
# skip naming it would be a verdict no reviewer reached.
#
# ANY WIDENING MUST MEET THE VERIFICATION BAR. A skip is recorded on the model's
# word unless something checks it against the resolver's output, as
# review-report-preserve's unverified_skip does for best-practice:no-applicable
# (refusing `skip-unverified`). A new lens or reason added here — above all one
# that maps to `no findings` — needs the same check there, or it is a verdict
# no resolver vouched for. That check is detection, not authentication (its
# limit is stated beside unverified_skip), so it is NOT enough to make a lens
# that blocks — security above all — skippable.
my %SKIPPABLE = ('best-practice' => {'no-applicable' => 1, 'resolve-failed' => 1},
                 'misalignment'  => {'resolve-failed' => 1});

# True when ($lens, $reason) may be recorded skipped. Every reader and writer of
# a skipped set asks this: parse_skipped, compose_round, the round parser.
sub skip_admitted {
    my ($lens, $reason) = @_;
    return defined $lens && defined $reason && $SKIPPABLE{$lens} && $SKIPPABLE{$lens}{$reason}
         ? 1 : 0;
}

# The one grammar of a skipped lens and its reason: the name both halves share,
# and the `<lens>:<reason>` pair the Task Reference line and parse_skipped read;
# the round record's `lens <l> skipped <r>` line is built from the name. The pair
# captures nothing, so a pattern it is composed into keeps its own group numbers.
our $SKIP_NAME_RE = qr/[a-z][a-z-]*/a;
our $SKIP_PAIR_RE = qr/$SKIP_NAME_RE:$SKIP_NAME_RE/a;

# The canonical text of a skipped set — [[lens, reason], …] or a round record's
# {lens => reason} — as `lens:reason` pairs, lens lowercased, sorted,
# comma-joined, so two sets compare as strings whichever form or order each was
# read in.
sub skipped_text {
    my ($set) = @_;
    my @pairs = ref $set eq 'HASH' ? map { [$_, $set->{$_}] } keys %$set : @$set;
    return join ',', sort map { lc($_->[0]) . ":$_->[1]" } @pairs;
}

# ([[lens, reason], …], undef) in the order given, or (undef, $why), $why ∈
# {empty, malformed, unknown-reviewer, unknown-reason, unskippable, duplicate} —
# a class, never the offending text, which a reader may have taken from a
# model-written file.
sub parse_skipped {
    my ($value) = @_;
    return (undef, 'empty') unless defined $value && !ref $value && length $value;
    my (@pairs, %seen);
    for my $item (split /,/, $value, -1) {
        my ($lens, $reason) = $item =~ /\A($SKIP_NAME_RE):($SKIP_NAME_RE)\z/a
            or return (undef, 'malformed');
        return (undef, 'unknown-reviewer') unless is_changeset_reviewer($lens);
        return (undef, 'unknown-reason') unless exists $SKIP_REASON_STATE{$reason};
        return (undef, 'unskippable') unless skip_admitted($lens, $reason);
        return (undef, 'duplicate') if $seen{$lens}++;
        push @pairs, [$lens, $reason];
    }
    return (\@pairs, undef);
}

# The scratch base/parent triad (Task 229), factored so the creating and the
# non-creating callers share one ordering rather than two copies of it. The base
# level MUST be checked before the parent is created or read: $SCRATCH_BASE
# names an intermediate level under world-writable /tmp, so a symlinked base has
# to be rejected before anything descends through it.
#
# Args: create => bool
# Returns: ($parent, undef) or (undef, $kind) where $kind ∈
#   {not_a_repo, symlink_parent, mkdir_failed, absent}. `absent` is reachable
#   only with create off, and means the level simply is not there yet — which
#   for a reader is "no marker", not a failure.
sub _scratch_levels {
    my (%opt) = @_;
    my $create = $opt{create} ? 1 : 0;
    my ($parent, $err) = scratch_parent();
    return (undef, $err) unless defined $parent;
    for my $dir ($SCRATCH_BASE, $parent) {
        mkdir($dir, 0700) if $create && !-d $dir;
        return (undef, 'symlink_parent') if -l $dir;     # lstat: reject a symlinked level
        return (undef, $create ? 'mkdir_failed' : 'absent') unless -d $dir;
    }
    return ($parent, undef);
}

# Mint a run id. `rand` is seeded automatically by perl and this value is an
# identity, not a secret: an adversary who can guess it can also read the marker
# it is written to. Two 16-bit draws rather than one 32-bit one so the value is
# the full 8 hex digits on every integer width.
sub mint_run_id {
    return sprintf('%d-%d-%04x%04x', time, $$, int(rand(65536)), int(rand(65536)));
}

# The absolute path of a family's run marker.
# Returns: ($path, undef) / (undef, $reason); in SCALAR context, $path or undef.
#
# The wantarray branch is not decoration. Without it
# `my $p = run_marker_path($f) or …` binds the COUNT of a two-element list — 2,
# always true — on failure and the error branch never runs; with a naive scalar
# return of the pair it binds $reason, which is true exactly when the call
# FAILED. Every sub in this section returns this shape, and the contract test
# asserts both contexts for each.
sub run_marker_path {
    my @r = _family_file($_[0], 'basename');
    return wantarray ? @r : $r[0];
}

# A per-family file in the scratch parent, named by %RUN_MARKER's $key.
# Returns ($path, undef) / (undef, $reason).
sub _family_file {
    my ($family, $key) = @_;
    my $spec = (defined $family && !ref $family) ? $RUN_MARKER{$family} : undef;
    return (undef, 'unknown_family') unless $spec;
    my ($parent, $err) = _scratch_levels(create => 0);
    return (undef, $err) unless defined $parent;
    return ("$parent/$spec->{$key}", undef);
}

# The absolute path of the shared launch ledger. Same shape as run_marker_path.
sub run_ledger_path {
    my ($parent, $err) = _scratch_levels(create => 0);
    return wantarray ? (undef, $err) : undef unless defined $parent;
    my $path = "$parent/$RUN_LEDGER_BASENAME";
    return wantarray ? ($path, undef) : $path;
}

# The ledger's lock path, beside the ledger. Same shape as run_ledger_path.
sub run_ledger_lock_path {
    my ($parent, $err) = _scratch_levels(create => 0);
    return wantarray ? (undef, $err) : undef unless defined $parent;
    my $path = "$parent/$RUN_LEDGER_LOCK_BASENAME";
    return wantarray ? ($path, undef) : $path;
}

# The checked scratch parent that holds run state (Task 318: the per-run
# directories hang below it). Same shape as run_ledger_path.
sub review_state_parent {
    my @r = _scratch_levels(create => $_[0] ? 1 : 0);
    return wantarray ? @r : $r[0];
}

# True when $s is a run id: the grammar every path component built from one
# must pass first.
sub is_run_id {
    my ($s) = @_;
    return defined $s && !ref $s && $s =~ $RUN_ID_RE ? 1 : 0;
}

# review_lock($path, $mode, $bound, \&code, \&log)
#   -> ('locked') | ('timeout') | ('unusable', $why)
#
# CWF::IO::with_flock with the one recovery the run boundary, the record step
# and the refresh share (Task 318, D5): a planted entry at the lock path (the
# causes `symlink` and `not-regular` only) is replaced with an empty regular file —
# write_bytes' temp-and-rename replaces any non-directory atomically and never
# writes through it — logged, and the lock retried ONCE. A directory there, or
# a failed replacement, is `unusable`: $why names the path and its manual
# removal, and is logged as `capture-lock-unusable`.
sub review_lock {
    my ($path, $mode, $bound, $code, $log) = @_;
    my ($got, $why) = CWF::IO::with_flock($path, $mode, $bound, $code);
    return ($got) unless $got eq 'unlockable';
    # Any other cause (a failed open or lock call: EMFILE, ENOLCK, …) says
    # nothing about the file, and replacing it would give a new inode beside a
    # holder of the old one: no exclusion.
    unless ($why eq 'symlink' || $why eq 'not-regular') {
        my $msg = "capture-lock-unusable: the lock on $path failed ($why); re-run";
        $log->($msg);
        return ('unusable', $msg);
    }
    my $replaced = eval { CWF::IO::write_bytes($path, '', mode => 0600); 1 };
    if ($replaced) {
        $log->("lock file $path was unusable ($why) — replaced");
        ($got, my $again) = CWF::IO::with_flock($path, $mode, $bound, $code);
        return ($got) unless $got eq 'unlockable';
        $why = $again;
    }
    my $msg = "capture-lock-unusable: the lock file $path cannot be used ($why); "
            . 'remove it by hand, then re-run';
    $log->($msg);
    return ('unusable', $msg);
}

# A family's capture lock path. Same shape as run_marker_path.
sub capture_lock_path {
    my @r = _family_file($_[0], 'lock');
    return wantarray ? @r : $r[0];
}

# Which family admits $phase, or undef. Relies on the disjointness invariant
# recorded at %RUN_MARKER.
sub run_marker_family_for_phase {
    my ($phase) = @_;
    if (defined $phase && !ref $phase) {
        for my $family (sort keys %RUN_MARKER) {
            next unless $RUN_MARKER{$family}{phases}{$phase};
            return wantarray ? ($family, undef) : $family;
        }
    }
    return wantarray ? (undef, 'unmapped_phase') : undef;
}

# Serialise a marker. The writer's half of the grammar, in the same file as the
# parser, so the two cannot drift.
# Args (named): task, phase, run required; rev, end, masked optional.
# Returns: ($text, undef) / (undef, $reason).
#
# Named, and an unknown key is `bad_arg`: two optional 40-hex fields side by side
# are exactly where a positional slip or a mistyped key yields a valid marker that
# silently lacks one. The PARSER stays lenient on unknown keys; only the writer
# is strict, because the writer is ours.
#
# `masked` (Task 302.2) is the plan family's masked plan identity: the sha256 of
# the plan file with its review record removed, which the plan round record
# transcribes. Its own 64-hex grammar, not $REV_RE: it is a sha256, not a git
# object name. Exported beside $REV_RE: the round record carries it too.
# `head` (Task 305) is the HEAD commit read before the changeset's E was built,
# so a commit made while E is built or the reviewers run is not folded into the
# round's recorded HEAD.
my %MARKER_ARGS = map { $_ => 1 } qw(task phase run rev end masked head);
our $MASKED_RE = qr/\A[0-9a-f]{64}\z/aa;
sub run_marker_text {
    return wantarray ? (undef, 'bad_arg') : undef if @_ % 2;
    my (%a) = @_;
    my $bad;
    $bad = 'bad_arg'   if grep { !$MARKER_ARGS{$_} } keys %a;
    my ($task, $phase, $run, $rev, $end, $masked, $head) = @a{qw(task phase run rev end masked head)};
    $bad = 'bad_task'  unless $bad || (defined $task  && $task  =~ /\A[0-9]+(?:\.[0-9]+)*\z/aa);
    $bad = 'bad_phase' unless $bad || (defined $phase && $phase =~ /\A[a-z-]+\z/aa);
    $bad = 'bad_run'   unless $bad || (defined $run && $run =~ $RUN_ID_RE);
    # `rev` and `end` are optional to WRITE — a caller with nothing to record omits
    # the line rather than writing a placeholder — but a supplied one is validated.
    $bad = 'bad_rev'   unless $bad || !defined $rev || (!ref $rev && $rev =~ $REV_RE);
    $bad = 'bad_end'   unless $bad || !defined $end || (!ref $end && $end =~ $REV_RE);
    $bad = 'bad_masked' unless $bad || !defined $masked || (!ref $masked && $masked =~ $MASKED_RE);
    $bad = 'bad_head'  unless $bad || !defined $head || (!ref $head && $head =~ $REV_RE);
    return wantarray ? (undef, $bad) : undef if $bad;
    my $text = "task=$task\nphase=$phase\nrun=$run\n";
    $text .= "rev=$rev\n" if defined $rev;
    $text .= "end=$end\n" if defined $end;
    $text .= "masked=$masked\n" if defined $masked;
    $text .= "head=$head\n" if defined $head;
    return wantarray ? ($text, undef) : $text;
}

# Parse marker text. GRAMMAR ONLY — no family, no lifetime; read_run_marker
# applies those, so this stays testable against a string.
#
# Returns: (\%fields, undef) / (undef, $reason), $reason ∈
#   {malformed, legacy}. %fields carries task, phase, run and epoch (the run
#   id's leading component, split out here so no caller re-parses it).
#
# A REPEATED KEY IS `malformed`, not last-wins. Appending one line is the
# cheapest way to alter a file you can only append to, and last-wins would make
# `task=1\n…\ntask=99\n` retarget a capture. An UNRECOGNISED key is ignored, so
# an older reader keeps working against a marker a newer writer extended.
sub parse_run_marker {
    my ($text) = @_;
    return wantarray ? (undef, 'malformed') : undef
        unless defined $text && !ref $text;
    my %kv;
    # `split /^/` + chomp, not `split /\n/`: docs/conventions/perl.md makes the
    # terminator-preserving form the default so a file's line model survives a
    # round trip, and a whole-file %LINE_MODEL_EXEMPT entry for Common.pm would
    # exempt far more than these two parsers.
    for my $line (split /^/, $text) {
        chomp $line;
        next if $line eq '';
        return wantarray ? (undef, 'malformed') : undef
            unless $line =~ /\A([a-z]+)=(.*)\z/a;
        my ($k, $v) = ($1, $2);
        return wantarray ? (undef, 'malformed') : undef if exists $kv{$k};
        $kv{$k} = $v;
    }
    # `legacy` is separate from `malformed` on purpose: a pre-Task-273 marker is
    # well-formed and simply predates the identity field, and a reader that
    # conflated the two would report tampering where there was only an old file.
    return wantarray ? (undef, 'legacy') : undef unless exists $kv{run};
    return wantarray ? (undef, 'malformed') : undef
        unless defined $kv{task} && $kv{task} =~ /\A[0-9]+(?:\.[0-9]+)*\z/aa;
    return wantarray ? (undef, 'malformed') : undef
        unless defined $kv{phase} && $kv{phase} =~ /\A[a-z-]+\z/aa;
    return wantarray ? (undef, 'malformed') : undef
        unless $kv{run} =~ $RUN_ID_RE;
    my %out = (task => $kv{task}, phase => $kv{phase}, run => $kv{run}, epoch => $1 + 0);
    # `rev` is OPTIONAL TO READERS and validated when present. Optional because a
    # marker written before Task 274 carries no `rev` and must still parse — the
    # missing field becomes a `no-rev` refusal at the one place that needs it, not
    # a parse failure everywhere. Validated because it names a directory that gets
    # committed.
    # `end` (Task 302.1: the reviewed end tree) and `head` (Task 305) follow
    # the same rule.
    for my $k (qw(rev end head)) {
        next unless exists $kv{$k};
        return wantarray ? (undef, 'malformed') : undef
            unless $kv{$k} =~ $REV_RE;
        $out{$k} = $kv{$k};
    }
    # `masked` (Task 302.2) likewise: optional, validated when present.
    if (exists $kv{masked}) {
        return wantarray ? (undef, 'malformed') : undef unless $kv{masked} =~ $MASKED_RE;
        $out{masked} = $kv{masked};
    }
    return wantarray ? (\%out, undef) : \%out;
}

# Read and fully validate a family's run marker: grammar, family membership and
# lifetime.
#
# Returns: (\%info, undef) / (undef, $reason), $reason ∈
#   {unknown_family, not_a_repo, absent, symlink_parent, mkdir_failed,
#    unreadable, malformed, legacy, foreign_phase, expired}.
# %info carries task, phase, run and epoch.
#
# EVERY refusal is a distinct token because every one of them means something
# different to the caller that has to explain itself in a log: `absent` is an
# ordinary first round, `legacy` is a migration, `expired` is a stale run,
# `malformed` is either corruption or tampering. Collapsing them into a boolean
# is what made the old capture path's single "no usable marker" line useless.
#
# O_NOFOLLOW (in CWF::IO::read_text) rather than `-l` then open: an lstat followed by
# an open is check-then-use, and a same-uid process can swap the file in the gap.
sub read_run_marker {
    my ($family, %opt) = @_;
    my $spec = (defined $family && !ref $family) ? $RUN_MARKER{$family} : undef;
    return wantarray ? (undef, 'unknown_family') : undef unless $spec;
    # `path =>` reads an archived marker (Task 318) with every check below; the
    # caller has walked to it and owns any check on the name.
    my ($path, $perr) = defined $opt{path} ? ($opt{path}) : run_marker_path($family);
    return wantarray ? (undef, $perr) : undef unless defined $path;
    # The shared bounded reader (Task 281): O_NONBLOCK and the regular-file test,
    # so a FIFO planted at the marker path cannot stall the fail-open hook that
    # reads it on every hand-back. ENOENT is the ordinary first round; anything
    # else (ELOOP for a planted symlink, EACCES, a FIFO, an oversize file) is a
    # refusal to be reported, never folded into it.
    my ($text, $why) = read_text($path, max => $RECORD_MAX_BYTES);
    unless (defined $text) {
        $why = 'unreadable' unless $why eq 'absent';
        return wantarray ? (undef, $why) : undef;
    }
    my ($info, $err) = parse_run_marker($text);
    return wantarray ? (undef, $err) : undef unless $info;
    return wantarray ? (undef, 'foreign_phase') : undef
        unless $spec->{phases}{ $info->{phase} };
    # The bound is two-sided. A future-dated epoch is not "extra fresh": a
    # well-formed far-future value would otherwise switch the lifetime off
    # entirely, which is the one thing this field exists to prevent.
    my $now = defined $opt{now} ? $opt{now} : time;
    my $age = $now - $info->{epoch};
    # `ttl => 'exempt'` WAIVES THE UPPER BOUND ONLY. The preserve helper runs
    # after the reviewers it is preserving, so a slow round can legitimately put
    # it past the lifetime — expiry there would lose the round's evidence. The
    # `$age < 0` half stands under exemption, for the reason two lines up: this
    # epoch becomes a committed directory name, and waiving both halves would
    # make a planted far-future marker name a directory of the attacker's
    # choosing with no bound at all.
    my $exempt = defined $opt{ttl} && $opt{ttl} eq 'exempt';
    return wantarray ? (undef, 'expired') : undef
        if ($age > RUN_MARKER_TTL && !$exempt) || $age < 0;
    return wantarray ? ($info, undef) : $info;
}

# Serialise one ledger entry — one line, two fields, both with a reader.
# Family, task and phase are deliberately NOT recorded: all three are
# re-derivable from the marker the run id names, and a field with no reader is a
# field that drifts.
# Returns: ($line, undef) / (undef, $reason).
sub ledger_entry_text {
    my ($agent_id, $run) = @_;
    return wantarray ? (undef, 'bad_agent_id') : undef
        unless defined $agent_id && !ref $agent_id && $agent_id =~ $AGENT_ID_RE;
    return wantarray ? (undef, 'bad_run') : undef
        unless defined $run && !ref $run && $run =~ $RUN_ID_RE;
    my $line = "agent_id=$agent_id run=$run\n";
    return wantarray ? ($line, undef) : $line;
}

# Read the whole ledger as { agent_id => { run => …, epoch => … } }.
#
# Returns: (\%entries, undef) / (undef, $reason), $reason ∈
#   {not_a_repo, absent, symlink_parent, mkdir_failed, unreadable, oversize,
#    malformed}.
#
# A DUPLICATE agent_id IS `malformed` for the whole file, matching the marker's
# repeated-key rule and for the same reason: the ledger is append-only, so
# appending a second line for an id already present is the cheapest in-place
# identity swap available, and "last one wins" would honour it.
sub read_ledger {
    my ($path) = @_;
    unless (defined $path && length $path) {
        my ($p, $err) = run_ledger_path();
        return wantarray ? (undef, $err) : undef unless defined $p;
        $path = $p;
    }
    my ($text, $why) = read_text($path, max => $RECORD_MAX_BYTES);
    # The ledger's reasons stay absent, oversize and unreadable: a symlink, a
    # non-regular file and invalid UTF-8 (corruption: CwF writes it ASCII) are
    # all a ledger that cannot be used.
    $why = 'unreadable' if defined $why && $why ne 'absent' && $why ne 'oversize';
    return wantarray ? (undef, $why) : undef if $why;
    my %entries;
    for my $line (split /^/, $text) {
        chomp $line;
        next if $line eq '';
        # An interleaved append can in principle tear a line; a torn line fails
        # this anchored match and makes the file `malformed`, which fails OPEN.
        # That is the right direction — a ledger that cannot be trusted must not
        # be used to refuse a real verdict.
        return wantarray ? (undef, 'malformed') : undef
            unless $line =~ /\Aagent_id=(\S+) run=(\S+)\z/aa;
        my ($id, $run) = ($1, $2);
        return wantarray ? (undef, 'malformed') : undef unless $id  =~ $AGENT_ID_RE;
        return wantarray ? (undef, 'malformed') : undef unless $run =~ $RUN_ID_RE;
        return wantarray ? (undef, 'malformed') : undef if exists $entries{$id};
        $entries{$id} = { run => $run, epoch => $1 + 0 };
    }
    return wantarray ? (\%entries, undef) : \%entries;
}

# The run id recorded for one agent_id at its LAUNCH.
# Returns: ($run, undef) / (undef, $reason). `unledgered` means the ledger was
# readable and this id simply is not in it — distinct from every reason the
# ledger itself could not be read, because the two call for opposite responses:
# `unledgered` is one reviewer with no start record (fail open, one line), an
# unreadable ledger is the whole round's attribution being unavailable.
sub read_ledger_entry {
    my ($path, $agent_id) = @_;
    return wantarray ? (undef, 'bad_agent_id') : undef
        unless defined $agent_id && !ref $agent_id && $agent_id =~ $AGENT_ID_RE;
    my ($entries, $err) = read_ledger($path);
    return wantarray ? (undef, $err) : undef unless $entries;
    my $e = $entries->{$agent_id};
    return wantarray ? (undef, 'unledgered') : undef unless $e;
    return wantarray ? ($e->{run}, undef) : $e->{run};
}

# The review window as the producer prints it, the one spelling of that grammar:
# the `# breach` and `# window-record` records carry it, and so does a recorded
# code-review disposition (CWF::TaskState). window_prefix_text is the writer's
# half, beside the parser's as run_marker_text is.
our $WINDOW_PREFIX_RE = qr/window (?<window>[0-9a-f]{40}) phase (?<phase>[a-j]) production (?<production>[0-9]+) cap (?<cap>[0-9]+) files (?<files>[0-9]+)/aa;

# The `window … files <n>` text of a window: anchor, phase, production, cap, files.
sub window_prefix_text {
    my (%w) = @_;
    return sprintf('window %s phase %s production %d cap %d files %d',
                   @w{qw(anchor phase production cap files)});
}

# The one `# breach` or `# window-record` record in a changeset artefact's
# context block (Task 302.2), the one reader of both: the waiver route
# cross-checks --window against the breach and takes its `end` from the window
# record, and the round writer corroborates a marker's `end` with the latter.
#
# Anchored to the producer's own sprintf shape, so the block's legend lines —
# `#   breach window <sha> …`, separated from a real one only by their indent —
# can never be a second match.
#
# Several records from ONE read of the block, so a caller relying on two of them
# cannot take them from two runs of a producer that replaced the file in between.
#
# Returns (\%rec_by_tag, undef, undef, $task) — each record's window (the start
# sha), phase, production, cap, files, prefix (the `window … files <n>` text), and
# end for a window record; $task the header's task path — or (undef, $why, $tag),
# $tag naming the record at fault (undef for a fault of the block itself), $why ∈
# read_context_block's causes plus `no-record`, `duplicate` and `unterminated`.
# `no-record`, not `absent`: the block reader's `absent` already means the
# artefact itself is missing, and a caller naming a recovery must tell a reaped
# artefact from one with no record.
#
# ORDER MATTERS: a duplicate is reported before a truncation, so the fault to
# fix is the one named.
#
# `credited` (Task 302.3) carries no window: its whole text after the tag is its
# own grammar, `none <reason>` (a decline, `reason` captured) or the narrowed form.
my %CONTEXT_RECORD_TAIL = (breach => '', 'window-record' => qr/ end (?<end>[0-9a-f]{40})/aa);
my %CONTEXT_RECORD_BARE = (credited => qr/(?:none (?<reason>[a-z-]+)|[0-9a-f]{12} (?:reviewed|waived) from task [0-9.]+ phase [a-j] [0-9]+ files [0-9]+ lines)/aa,
                           # Task 324: the reviewed end commit, which the seal's parent must be.
                           end => qr/(?<sha>[0-9a-f]{40})/aa);

sub context_records_of {
    my ($path, @tags) = @_;
    for my $tag (@tags) {
        Carp::croak('context_records_of: unknown record ' . ($tag // '(undef)'))
            unless defined $tag
                && (exists $CONTEXT_RECORD_TAIL{$tag} || exists $CONTEXT_RECORD_BARE{$tag});
    }
    Carp::croak('context_records_of: no record named') unless @tags;
    my ($lines, $why, $ended, $task) = read_context_block($path);
    return (undef, $why, undef) unless $lines;
    my %found;
    for my $tag (@tags) {
        my $re = exists $CONTEXT_RECORD_BARE{$tag}
               ? qr/\A\# \Q$tag\E $CONTEXT_RECORD_BARE{$tag}\z/aa
               : qr/\A\# \Q$tag\E (?<prefix>$WINDOW_PREFIX_RE)$CONTEXT_RECORD_TAIL{$tag}\z/aa;
        # A `# credited` line the grammar refuses is still that record, and
        # malformed: it counts toward the duplicate check and is never `no-record`.
        $found{$tag} = [map { $_ =~ $re ? { %+ }
                            : exists $CONTEXT_RECORD_BARE{$tag} && /\A\# \Q$tag\E / ? { malformed => 1 }
                            : () } @$lines];
        return (undef, 'duplicate', $tag) if @{ $found{$tag} } > 1;
    }
    return (undef, 'unterminated', undef) unless $ended;
    my %rec;
    for my $tag (@tags) {
        return (undef, 'no-record', $tag) unless @{ $found{$tag} };
        return (undef, 'malformed', $tag) if $found{$tag}[0]{malformed};
        $rec{$tag} = $found{$tag}[0];
        next if exists $CONTEXT_RECORD_BARE{$tag};
        $rec{$tag}{$_} += 0 for qw(production cap files);
    }
    return (\%rec, undef, undef, $task);
}

# read_free_text_file($path, flag => '--x-file', single_line => 0|1) -> $text
#
# The one reader for free text a model hands a helper through a file (Task 299):
# the Bash tool has one shell string, so a value written there is shell-parsed,
# and a file is the only form that reaches the helper verbatim. Dies with a
# message starting "$flag: "; the caller adds its own prefix.
#
# Bound to a task-<num> leaf of the CwF scratch parent, never the repository: a file under the repo
# could be any tracked or secret file, and its content would land in a committed
# artefact. The levels are checked for owner and no group/other WRITE, not with
# owned_and_private: `mkdir -m 0700 -p` sets only the leaf's mode, so under umask
# 022 the base and parent are 0755, and refusing those would refuse every read
# on a default host. What matters is that no other uid can swap a file there.
sub read_free_text_file {
    my ($path, %opt) = @_;
    my $flag = $opt{flag} // '--file';
    die "$flag: no path given\n" unless defined $path && length $path;
    my ($parent, $kind) = _scratch_levels(create => 0);
    unless (defined $parent) {
        die "$flag: not inside a git repository\n" if $kind eq 'not_a_repo';
        die "$flag: a scratch level is a symlink (under $SCRATCH_BASE); refusing to read through it\n"
            if $kind eq 'symlink_parent';
        die "$flag: the CwF scratch directory does not exist; create it with "
          . "`mkdir -m 0700 -p` and Write the file there\n";
    }
    my $level_ok = sub {
        my ($level) = @_;
        my @st = lstat $level;
        die "$flag: scratch level " . printable($level) . " is not a directory owned by you, "
          . "or is group- or other-writable; run `chmod go-w` on it, or remove it if it is not yours\n"
            unless @st && ($st[2] & 0170000) == 0040000 && $st[4] == $> && !($st[2] & 022);
    };
    $level_ok->($_) for $SCRATCH_BASE, $parent;
    die "$flag: " . printable($path) . ": no such file (did the Write land?)\n"
        unless -e $path || -l $path;
    die "$flag: " . printable($path) . ": not under the CwF scratch directory " . printable($parent) . "\n"
        unless path_contained($path, $parent);
    # Directly in a task leaf, never the parent itself: the parent holds CwF's own
    # review state (run markers, the ledger, capture records), which a wrong path
    # would otherwise copy into a commit and then delete.
    require Cwd;
    my $rparent = Cwd::abs_path($parent);
    my $leaf    = File::Basename::dirname(Cwd::abs_path($path));
    die "$flag: " . printable($path) . ": must be directly in a task-<num> directory under "
      . printable($parent) . "\n"
        unless $leaf =~ m{\A\Q$rparent\E/task-$SCRATCH_TASK_NUM\z};
    $level_ok->($leaf);
    my ($s, $why, $st, $detail) = read_text($path, max => 65536);
    die "$flag: too large: " . printable($path) . " ($detail)\n"
        if !defined $s && $why eq 'oversize';
    die "$flag: not valid UTF-8: " . printable($path) . "\n"
        if !defined $s && $why eq 'invalid-utf8';
    die "$flag: " . printable($path) . ": $why ($detail)\n" unless defined $s;
    die "$flag: " . printable($path) . ": not owned by you\n" unless $st->[4] == $>;
    $s =~ s/\n\z//;
    if ($opt{single_line}) {
        die "$flag: must be one line, with no control characters\n" if $s =~ $LINE_BREAKING;
    } else {
        die "$flag: control characters other than tab and newline are not allowed\n"
            if $s =~ /(?![\t\n])$LINE_BREAKING/;
    }
    die "$flag: empty: " . printable($path) . "\n" unless $s =~ /\S/;
    return $s;
}

# Is this read_free_text_file refusal about what the file HOLDS (an argument
# error) rather than where it is? Beside the reader so the wording and its
# classification change together. Every content refusal names its reason
# straight after the flag, before any path, so a path cannot decide the answer.
sub free_text_refusal_is_content {
    my ($msg) = @_;
    return $msg =~ /\A--[\w-]+: (?:must be one line|control characters|not valid UTF-8|empty|too large)\b/ ? 1 : 0;
}

# --- The capture record (Task 281) -------------------------------------------
#
# WHAT IT ANSWERS. Was the file at a report path written by the capture path?
# The report paths sit at predictable names in a directory the Bash tool can
# write, and until this record a report planted there before the real one
# arrived took the reviewer's slot under the monotonic rule — or, planted after,
# was preserved as the round's evidence. Each capture write now appends
# `run=… phase=… reviewer=… sha256=…` BEFORE it writes the report, so a report
# path whose bytes have no line for (run, phase, reviewer) was not written by it.
#
# WHY NOT THE LEDGER. Its grammar is one line per agent_id and a duplicate makes
# the whole file `malformed`, which fails the straggler refusal OPEN; a capture
# writes up to twice per reviewer per run (create + upgrade).
#
# ONE FILE PER FAMILY, RESET TO EMPTY AT THAT FAMILY'S RUN BOUNDARY
# (CWF::ArtefactHelpers::begin_review_run). Only the current run's lines are
# ever read, so earlier runs' lines have no reader and need no compaction; and an
# EMPTY file rather than none means a record missing mid-run is itself a signal.
#
# THE DIGEST IS OVER THE OCTETS WRITTEN, and every verifier hashes raw file
# bytes. Hashing text decoded through :encoding(UTF-8) would make every
# non-ASCII report unverifiable, and read as a plant.
#
# THE BOUNDARY: the record is in the scratch parent, inside the Bash-tool sandbox's
# write allowlist. It detects a writer that does not know about it. An informed
# same-uid writer — a prompt-injected reviewer with Bash, or the parent session —
# can forge both the report and its line. Not defended.

# The absolute path of a family's capture record. Same shape as run_marker_path.
sub capture_record_path {
    my @r = _family_file($_[0], 'record');
    return wantarray ? @r : $r[0];
}

# Compose one capture-record line for $octets (the exact bytes about to be
# written). Validated like ledger_entry_text: every field reaches a
# line-oriented file, and a field carrying a space or newline would forge one.
# Returns ($line, undef) / (undef, $reason).
sub capture_record_line {
    my ($run, $phase, $lens, $octets) = @_;
    return wantarray ? (undef, 'bad_run') : undef
        unless defined $run && !ref $run && $run =~ $RUN_ID_RE;
    # A phase no family admits would record a line no reader ever looks up.
    return wantarray ? (undef, 'bad_phase') : undef
        unless defined scalar run_marker_family_for_phase($phase);
    return wantarray ? (undef, 'bad_lens') : undef unless is_changeset_reviewer($lens);
    return wantarray ? (undef, 'not_octets') : undef
        unless defined $octets && !ref $octets && !utf8::is_utf8($octets);
    require Digest::SHA;
    my $line = "run=$run phase=$phase reviewer=$lens sha256="
             . Digest::SHA::sha256_hex($octets) . "\n";
    return wantarray ? ($line, undef) : $line;
}

# Does the family's record list $octets for (run, phase, lens)? The one
# provenance question the capture path and the classify both ask.
# %opt: path => an explicit record path (tests).
#
# Returns (1 | 0, undef) — a known answer; 0 includes a record that was read and
# holds nothing for this key — or (undef, $why) when the record could not be
# read at all. The two must never be confused: only a 0 is evidence that a report
# is not the capture path's, and a destructive action is never taken on the
# absence of evidence. In SCALAR context, the answer alone (undef when unknown).
#
# A malformed line is IGNORED rather than failing the file (the ledger's rule is
# the opposite): a line can only ADMIT bytes, so ignoring one can only make a
# report less trusted, never more.
sub capture_record_admits {
    my @r = _capture_record_admits(@_);
    return wantarray ? @r : $r[0];
}

sub _capture_record_admits {
    my ($run, $phase, $lens, $octets, %opt) = @_;
    my $path = $opt{path};
    unless (defined $path) {
        my ($family) = run_marker_family_for_phase($phase);
        return (undef, 'unmapped_phase') unless defined $family;
        my $err;
        ($path, $err) = capture_record_path($family);
        return (undef, $err) unless defined $path;
    }
    my ($text, $why) = read_text($path, max => $RECORD_MAX_BYTES);
    $why = 'unreadable' if defined $why && $why ne 'absent' && $why ne 'oversize';
    return (undef, $why) unless defined $text;
    require Digest::SHA;
    my $sha = Digest::SHA::sha256_hex(defined $octets ? $octets : '');
    for my $line (split /^/, $text) {
        chomp $line;
        next unless $line =~ /\Arun=(?<run>\S+) [ ] phase=(?<phase>[a-z-]+) [ ]
                               reviewer=(?<lens>[a-z-]+) [ ] sha256=(?<sha>[0-9a-f]{64})\z/xaa;
        return (1, undef) if $+{run} eq $run && $+{phase} eq $phase && $+{lens} eq $lens
                          && $+{sha} eq $sha;
    }
    return (0, undef);
}

# The standing-requirements convention, resolved through ONE named point so the
# copier's splice and plan-mechanical-check's comparison cannot disagree about
# which file they are talking about. Today it returns a single path; the value is
# in there being one place for the backlogged .cwf.local/ override to change.
# Args: $cwf_root (i.e. find_git_root() . '/.cwf')
# Returns: absolute path
# The section-body normalisation, in ONE place because three consumers must
# agree on it byte for byte: md_section (both callers read through it) and
# template-copier-v2.1's anchor re-verification, which compares post-substitution
# content that never passes through md_section and so cannot borrow its result.
# An earlier revision carried these three lines in both files while asserting in
# a comment that the rule was "stated in one place" — the exact drift this task
# exists to close, in the task that closes it.
#
# The rule: trailing whitespace per line, and the final newline. NOTHING else.
# Leading indentation, blank lines and internal spacing are all significant; an
# editor touching either file must not be able to manufacture a finding, and
# must not be able to hide one either.
#
# Args: $lines (arrayref of lines, each with its newline)
# Returns: the normalised text
sub md_normalise_section {
    my ($lines) = @_;
    my @out = @$lines;
    s/[ \t]+$//mg for @out;
    my $text = join '', @out;
    $text =~ s/\n*\z/\n/ if length $text;
    return $text;
}

sub standing_requirements_path {
    my ($cwf_root) = @_;
    return "$cwf_root/docs/conventions/standing-requirements.md";
}

# The markdown reader, resolved from THIS module's directory (.cwf/lib/CWF/ ->
# ../../ is .cwf/), NOT the caller's $FindBin::Bin: FindBin::Bin is the
# entry-point script's directory, so a caller under t/ would resolve it to a
# non-existent t/cwf-markdown-reader. Package-scoped and overridable so a test
# can `local`-point it at a missing path to exercise 'readfail' without a
# fixture tree (mirrors $SCRATCH_BASE).
# __FILE__ also keeps the exec target inside the hash-recorded tree, which
# $FindBin::Bin would not.
our $MARKDOWN_READER = File::Basename::dirname(__FILE__)
    . '/../../scripts/command-helpers/cwf-markdown-reader';

# Extract one level-2 section by exact title. Owns the reader invocation, every
# failure disposition and the body normalisation, so the two consumers cannot
# disagree by so much as a trailing newline — two implementations differing that
# way would produce a finding on every task that nobody wrote.
#
# Follows CWF::Validate::SectionRefs::_headings (SectionRefs.pm:273-324), which
# already invokes this reader from library code on the `cwf-manage validate`
# path: fixed-path target, -x pre-check, no shell, a `--` terminator, output
# decoded once, and a full status decode including signal death.
#
# Args: $path, $title
# Returns: ($errkind, $text, $first_line, $last_line)
#   $errkind is FIRST, not last: a caller writing `my ($text) = md_section(...)`
#   would otherwise bind cleanly and silently discard the disposition.
#   undef       success
#   'nomatch'   no such section (reader exit 1)
#   'readfail'  reader missing/not executable, fork failure, signal death, or
#               reader exit >= 2
#   'empty'     matched, but the body is empty
#   'multiple'  more than one matching section (see the -n 2 probe below)
# Callers decide the disposition; this sub never decides for them, because the
# two callers dispose of 'nomatch' in OPPOSITE directions.
sub md_section {
    my ($path, $title) = @_;

    return ('readfail', undef, undef, undef) unless -x $MARKDOWN_READER;

    # --exact --level 2 -n 1 are all load-bearing: the reader's default match is
    # a case-insensitive SUBSTRING at ANY level and with no -n it emits EVERY
    # match, so a heading merely containing the needle would extract a doubled
    # block at exit 0. The `--` is equally load-bearing rather than tidy: the
    # reader configures permute, so a $title of `--title-pcre` with no
    # terminator is consumed as an option (and compiles its argument as a
    # regex). Line numbers are deliberately KEPT: the emitted prefix is what
    # gives the splice its destination range, and re-deriving section boundaries
    # by scanning /^## / would be fence-unaware — a second markdown parser.
    my @argv = ('section', '--exact', '--level', '2', '-n', '1', '--', $title, $path);

    # stderr is inherited by design.
    my ($out, $code) = capture_cmd({ stderr => 'inherit' }, $MARKDOWN_READER, @argv);
    # A signal-killed reader is -2, never 0: a reader dying mid-write would
    # otherwise yield a TRUNCATED section at "exit 0, non-empty body", spliced
    # with no abort firing.
    return ('readfail', undef, undef, undef) if $code < 0;
    return ('nomatch',  undef, undef, undef) if $code == 1;
    return ('readfail', undef, undef, undef) if $code >= 2;
    my $chars = eval { decode_text($out, $path) };
    return ('readfail', undef, undef, undef) unless defined $chars;
    my @lines = split /^/, $chars;

    my ($first, $last);
    my @body;
    for my $line (@lines) {
        # The reader prefixes each line with its real file line number, as
        # sprintf("%5d  %s") — a right-aligned number then exactly two spaces
        # (cwf-markdown-reader:598). Anything after those two spaces is content,
        # including its own leading indentation.
        if ($line =~ s/\A *(\d+)  //) {
            $first = $1 unless defined $first;
            $last  = $1;
        }
        push @body, $line;
    }

    # Normalisation is trailing whitespace per line and the final newline, and
    # NOTHING else. Stated in one place because the splice and the check must
    # agree; an editor touching either file must not be able to manufacture a
    # finding. This covers section BODIES. Heading matching is a separate
    # question, and it is the FILE side that is safe: the reader's heading
    # grammar strips trailing whitespace from every captured title
    # (CWF::MarkdownParser::heading_of), so a trailing space after
    # `## Standing Requirements` in either file still matches — reflowing the
    # convention cannot break task creation, and cannot silence the check.
    # Only the NEEDLE is untrimmed: --exact sets $needle = $title verbatim
    # (:470) and compares eq (:484). Both callsites pass a literal constant, so
    # that side is bounded by construction. Pinned in t/common.t.
    my $text = md_normalise_section(\@body);

    # A section we could not locate at all is a read failure, not an empty one.
    return ('readfail', undef, undef, undef) unless defined $first;

    # Emptiness is a property of the BODY, not of the section: $text always
    # carries the heading, so testing $text would never be empty. A heading with
    # a gutted body is precisely the deviation the check exists for.
    #
    # 'empty' STILL CARRIES ITS TEXT AND RANGE, unlike the other error kinds.
    # The section was located; only its body is empty, and the heading line is a
    # perfectly well-defined range. Returning undefs here was a real defect: the
    # copier deliberately tolerates 'empty' on the template side (the anchor's
    # placeholder body is about to be discarded anyway), so undef line numbers
    # reached the splice, which then died INSIDE the copy loop — after the task
    # directory and a-task-plan.md had been written, breaching the very
    # abort-before-any-write invariant the pre-flight exists to uphold.
    my $body_has_content = grep { /\S/ } @body[1 .. $#body];
    return ('empty', $text, $first, $last) unless $body_has_content;

    # A duplicate heading is invisible to -n 1: with -n supplied the reader notes
    # only indices that DO NOT exist (cwf-markdown-reader:500-511), so two
    # matching headings give exit 0, the FIRST body and no note — both consumers
    # would silently take the first and the check would compare them and report
    # clean. Probe for a second: `next unless @chosen` leaves the found flag
    # false when index 2 does not exist, so exit 1 means exactly one and exit 0
    # means a duplicate.
    #
    # The probe wants neither the child's stdout nor its stderr — on the
    # ordinary single-section file the reader emits "note: no section #2", which
    # is the SUCCESS signal here and would otherwise print on every task
    # creation. That is exactly run_quiet's job, so use it rather than
    # hand-rolling a fork: an earlier revision of this sub redirected the
    # PROCESS-GLOBAL STDERR to /dev/null and restored it afterwards, which put
    # the ability to report any failure at all on a code path that could itself
    # fail. run_quiet redirects only in the child, so the class is gone rather
    # than guarded.
    #
    # run_quiet reads a signal-killed child as -2, never 0, and 0 is precisely
    # the value that means "a second section exists" here.
    my @probe = ('section', '--exact', '--level', '2', '-n', '2', '--', $title, $path);
    my $pcode = run_quiet($MARKDOWN_READER, @probe);
    return ('readfail', undef, undef, undef) if $pcode < 0;
    return ('multiple', undef, undef, undef) if $pcode == 0;

    return (undef, $text, $first, $last);
}

1;

=encoding UTF-8

=head1 NAME

CWF::Common - Common utilities for CWF command helpers

=head1 SYNOPSIS

    use CWF::Common qw(format_error);

    die format_error("validation", "Invalid task-num", "script <task-num>");

=head1 DESCRIPTION

Common utilities used across the CWF command helpers.

=head1 FUNCTIONS

=head2 format_error($type, $message, $usage)

Formats error messages consistently across all modules.

Args:
  $type    - Error type (e.g., "validation", "execution")
  $message - Error message text
  $usage   - Optional usage string to append

Returns: Formatted error string ready to print or die with

Example:
  die format_error("validation", "Invalid task-num", "context-manager hierarchy <task-num>");

=head2 parse_run_marker($text)

Parses run-marker text. Grammar only — no family membership, no lifetime.

Returns C<(\%fields, undef)> or C<(undef, $reason)>, where C<$reason> is
C<malformed> or C<legacy> (a pre-Task-273 marker with no C<run=> field, which is
a migration rather than corruption and is reported as such). C<%fields> carries
C<task>, C<phase>, C<run> and C<epoch>, and C<rev> and C<end> when the marker
records them.

C<rev> — the 40-hex identity of the bytes under review — and C<end> — the end
tree reviewed (Task 302.1) — are optional to readers so an older marker still
parses, and validated when present.

A repeated key is C<malformed> rather than last-wins; an unrecognised key is
ignored, so an older reader still works against a marker a newer writer
extended.

=head2 run_key($rev, $epoch)

Composes a preserved round's directory name, C<< <rev12>-<epoch> >>. Returns
C<($key, undef)> or C<(undef, $reason)>, C<$reason> one of C<bad_rev>,
C<bad_epoch>.

The recogniser C<$RUN_KEY_RE> is exported alongside it and admits a bare
C<< <rev12> >> as well, because keys recorded before Task 274 have no epoch
suffix. Composer and recogniser are in one file on purpose; see the comment at
their definition.

=head2 read_run_marker($family, %opt)

Reads and fully validates C<$family>'s marker: grammar, membership of that
family's admitted phase set, and the C<RUN_MARKER_TTL> lifetime (two-sided — a
future-dated epoch is C<expired>, not extra-fresh). C<%opt> takes C<now> to
make the lifetime testable without sleeping, and C<< ttl => 'exempt' >> to waive
the lifetime's B<upper> bound only — the future-dated refusal always stands.

Returns C<(\%info, undef)> or C<(undef, $reason)>, C<$reason> one of
C<unknown_family>, C<not_a_repo>, C<absent>, C<symlink_parent>, C<mkdir_failed>,
C<unreadable>, C<malformed>, C<legacy>, C<foreign_phase>, C<expired>.

B<Return-shape contract, shared by every sub in this group.> The pair is
returned in list context and the RESULT alone in scalar context. The scalar
branch is load-bearing: C<my $i = read_run_marker($f) or ...> would otherwise
bind the list's count (2, always true) and never take the error branch.

=head1 AUTHOR

Coding with Files (CWF) System

=head1 SEE ALSO

L<CWF::VersionRouter>, L<CWF::TaskPath>

=cut
