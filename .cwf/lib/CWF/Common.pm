package CWF::Common;
#
# CWF::Common - Common utilities for CWF command helpers
#
# Provides shared functionality like PERL5OPT configuration checking
# and error formatting that was previously duplicated across modules.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use POSIX ();

our @EXPORT_OK = qw(check_perl5opt format_error parse_semver version_cmp find_git_root resolve_head_sha generate_slug run_quiet scratch_parent scratch_dir scratch_fail_hint path_contained owned_and_private changeset_reviewers is_changeset_reviewer reviewer_from_agent_type reviewer_from_plan_agent_type reviewer_and_family_from_agent_type review_report_path append_diagnostic);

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

# Check PERL5OPT environment configuration
# Args: none
# Returns: none (warns if not configured)
sub check_perl5opt {
    unless ($ENV{PERL5OPT} && $ENV{PERL5OPT} =~ /-C/) {
        warn "WARNING: PERL5OPT lacks the -C flags needed for Unicode handling.\n";
        warn "CWF installs env.PERL5OPT=-CDSLA into this project's .claude/settings.json;\n";
        warn "run 'cwf-manage update' if it is missing, then restart Claude Code so the\n";
        warn "session picks it up. A script run outside a Claude Code tool call won't\n";
        warn "inherit that setting — export PERL5OPT=-CDSLA in your shell for those cases.\n\n";
    }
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
    my @p = ($tag =~ /^v(\d+)\.(\d+)\.(\d+)$/);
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
# The git invocation is argument-free, so the backtick form carries no
# interpolation surface; the single-value output needs only chomp (no NUL/list
# parsing). `--path-format=absolute` must precede `--git-common-dir` and
# guarantees an absolute path, so stripping the literal `/.git` suffix is a
# well-defined parent derivation (no need for File::Spec canonicalisation).
#
# Returns: absolute path string, or undef if not inside a git repo.
sub find_git_root {
    my $common = `git rev-parse --path-format=absolute --git-common-dir 2>/dev/null`;
    chomp $common;
    $common =~ s{/+$}{};                      # normalise trailing slash before matching
    if (length $common && $common =~ s{/\.git$}{}) {
        return $common if length $common;     # parent of the common .git dir == main root
    }
    my $root = `git rev-parse --show-toplevel 2>/dev/null`;
    chomp $root;
    return length $root ? $root : undef;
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
    return (undef, 'bad_num') unless defined $num && $num =~ /\A[0-9]+(?:\.[0-9]+)*\z/aa;
    my ($parent, $err) = scratch_parent();
    return (undef, $err) unless defined $parent;
    for my $dir ($SCRATCH_BASE, $parent) {              # base BEFORE parent (ordering matters)
        mkdir($dir, 0700) unless -d $dir;
        return (undef, 'symlink_parent') if -l $dir;    # lstat: reject a symlinked level
        return (undef, 'mkdir_failed')   unless -d $dir; # level could not be created
    }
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
    my $sha = `git rev-parse HEAD 2>/dev/null`;
    chomp $sha;
    return $sha =~ /^[0-9a-f]{40}$/ ? $sha : undef;
}

# Run a command in list form, suppressing its stdout/stderr.
#
# List form (no shell) so a derived argument — e.g. a branch name taken from an
# on-disk task dirname — cannot inject shell metacharacters. The post-failed-exec
# child uses POSIX::_exit (not exit) to skip inherited END blocks: CWF::Common is
# broadly imported, and a caller's END (e.g. File::Path cleanup) firing in the
# forked child could delete the parent's state (Task-159 convention).
#
# Args: @cmd (command and arguments)
# Returns: the child's exit code ($? >> 8), or -1 if fork failed.
sub run_quiet {
    my @cmd = @_;
    my $pid = fork();
    return -1 unless defined $pid;
    if ($pid == 0) {
        open(STDIN,  '<', '/dev/null');
        open(STDOUT, '>', '/dev/null');
        open(STDERR, '>', '/dev/null');
        exec(@cmd) or POSIX::_exit(127);
    }
    waitpid($pid, 0);
    return $? >> 8;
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
my @CHANGESET_REVIEWERS = qw(best-practice improvements misalignment robustness security);
my %IS_CHANGESET_REVIEWER = map { $_ => 1 } @CHANGESET_REVIEWERS;

# The five changeset-review reviewer names, in lexical order (the same order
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
# symlink.
#
# FAILURE IS SWALLOWED BY DESIGN — a considered exception, not an oversight.
# Every caller is a hook on a fail-open path: a hook that dies while recording
# why it bailed would trap the subagent it was trying to let through, turning a
# diagnostic into an outage. The trace is best-effort; the fail-open invariant
# is not.
#
# Args: $file (absolute path), $line (text, no trailing newline needed)
# Returns: 1 if the line was written, 0 otherwise. Never dies, never warns.
sub append_diagnostic {
    my ($file, $line) = @_;
    return 0 unless defined $file && length $file;
    return 0 unless defined $line && !ref $line;
    require Fcntl;
    chomp(my $text = $line);
    sysopen(my $fh, $file,
            Fcntl::O_WRONLY() | Fcntl::O_APPEND() | Fcntl::O_CREAT() | Fcntl::O_NOFOLLOW(),
            0600) or return 0;
    # Declare the encoding rather than inheriting an ambient default. Callers
    # interpolate repo-derived paths, so a non-ASCII path would put wide
    # characters on a raw handle and warn — breaching this sub's documented
    # "never dies, never warns" contract. Hooks are harness-launched and do not
    # call check_perl5opt, and -CDSLA's `L` makes the default locale-conditional
    # anyway, so nothing in-process guarantees a layer. Matches the marker
    # reader in subagentstop-changeset-review-capture.
    binmode($fh, ':encoding(UTF-8)') or do { close $fh; return 0 };
    # One print => one write() => atomic append for a line this short (O_APPEND).
    my $ok = print { $fh } "$text\n";
    # close is part of the write, not cleanup: print only reports the buffered
    # write, so a flush failure (disk-full, NFS) surfaces here and nowhere else.
    # Discarding it would let this sub return 1 — "the line was written" per the
    # contract above — for a line that never reached the file.
    $ok = 0 unless close $fh;
    return $ok ? 1 : 0;
}

1;

=head1 NAME

CWF::Common - Common utilities for CWF command helpers

=head1 SYNOPSIS

    use CWF::Common qw(check_perl5opt format_error);

    check_perl5opt();  # Warns if PERL5OPT not configured
    die format_error("validation", "Invalid task path", "script <task-path>");

=head1 DESCRIPTION

Common utilities used across all CIG command helper modules.
Eliminates 78 lines of duplication (PERL5OPT check duplicated 13 times).

=head1 FUNCTIONS

=head2 check_perl5opt()

Checks if PERL5OPT is configured for Unicode handling. Warns if not.

The PERL5OPT environment variable should include the -C flag for proper Unicode
handling. CWF installs C<env.PERL5OPT=-CDSLA> into the project's
C<.claude/settings.json> (via C<cwf-claude-settings-merge>), which Claude Code
applies to tool-call environments. If not present at runtime, warns the user
with instructions to run C<cwf-manage update> (and to export the variable for
non-tool-call shells).

=head2 format_error($type, $message, $usage)

Formats error messages consistently across all modules.

Args:
  $type    - Error type (e.g., "validation", "execution")
  $message - Error message text
  $usage   - Optional usage string to append

Returns: Formatted error string ready to print or die with

Example:
  die format_error("validation", "Invalid task path: 999", "context-manager hierarchy <task-path>");

=head1 AUTHOR

Coding with Files (CWF) System

=head1 SEE ALSO

L<CWF::VersionRouter>, L<CWF::TaskPath>

=cut
