package CWF::ArtefactHelpers;
#
# CWF::ArtefactHelpers - Shared file/JSON/path utilities for artefact-handling
# helpers (cwf-apply-artefacts, cwf-claude-settings-merge).
#
# Goals:
#   - One validated path-allowlist + atomic-write code path across both helpers.
#   - Binary-safe SHA256 matching CWF::Validate::Security::_sha256.
#   - No side effects beyond what each sub explicitly does.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp qw(croak);
use Errno ();          # populates %! for the ENOENT test in _resolve_mode
use Digest::SHA qw(sha256_hex);
use JSON::PP;
use File::Temp ();
use File::Basename qw(dirname basename);

our @EXPORT_OK = qw(
    read_json_file
    atomic_write_json
    atomic_write_text
    validate_write_path_allowlist
    validate_read_path_allowlist
    compute_file_sha256
    read_file_raw
);

# read_json_file($path) -> decoded JSON ref, or dies on error.
sub read_json_file {
    my ($path) = @_;
    open(my $fh, '<:raw', $path)
        or die "[CWF] ERROR: cannot open $path: $!\n";
    local $/;
    my $blob = <$fh>;
    close $fh;
    my $obj = eval { JSON::PP->new->decode($blob) };
    die "[CWF] ERROR: cannot parse $path: $@\n" if $@;
    return $obj;
}

# atomic_write_json($path, $data, %opts) -> dies on error.
# Writes pretty-printed canonical JSON via same-directory temp + rename.
sub atomic_write_json {
    my ($path, $data, %opts) = @_;
    my $encoder = JSON::PP->new->pretty->indent_length(2)->canonical;
    my $blob    = $encoder->encode($data);
    return atomic_write_text($path, $blob, %opts);
}

# _resolve_mode($path, $requested) -> a numeric mode, or croaks.
#
# The single place a caller's permission intent is turned into the mode the new
# inode will carry. Every branch that can croak is a CALLER fault, which is why
# they croak rather than die: the useful line number is the call site's.
#
# `'preserve'` is the destination's own mode, unmodified apart from the 07000
# strip. It deliberately does NOT narrow: a wide mode on a host-owned file is
# the host's choice, and rewriting it would be an unrequested change to a file
# CwF does not own. The name has to mean what it says, because it is what six
# call sites will trust.
#
# The setuid/setgid/sticky strip applies to both branches, so it is a property
# of this helper rather than of one value: carrying those bits onto a NEW inode
# CwF creates is CwF's act, not the host's.
#
# The symlink and non-regular refusals belong to `'preserve'` ALONE. Numeric
# callers keep today's replace-the-destination semantics, which TWO call sites
# document a reliance on — `security-review-changeset`'s run marker and
# `plan-mechanical-check`'s — where the same-directory temp plus rename REPLACES
# a pre-planted symlink rather than following it. Refusing unconditionally would
# convert that defence into an availability defect.
#
# (`backlog-manager` is deliberately NOT in that list, though it looks like it
# belongs: it refuses a symlink itself before writing, and its write now takes
# the `'preserve'` branch, which refuses one again. It relies on the refusal,
# not on the replacement.)
#
# Under `'preserve'` the refusal is required instead, because lstat reports 0777
# on a symlink and "preserving" that would publish a world-writable file.
sub _resolve_mode {
    my ($path, $requested) = @_;

    croak "atomic_write_text: mode must be a numeric mode or 'preserve', not undef"
        unless defined $requested;
    croak "atomic_write_text: mode must be a numeric mode or 'preserve', not a "
        . ref($requested) . " reference"
        if ref $requested;

    if ($requested !~ /\A[0-9]+\z/) {
        croak "atomic_write_text: mode must be a numeric mode or 'preserve', "
            . "not '$requested'"
            unless $requested eq 'preserve';

        # ENOENT is "nothing to preserve"; every other lstat failure means the
        # destination may well exist and we simply could not look at it
        # (EACCES on a parent, ELOOP, ENAMETOOLONG, EIO). Falling back to 0600
        # there would NARROW a file this branch exists to leave alone — the one
        # thing 'preserve' promises not to do — so the distinction is checked
        # rather than assumed.
        my @st = lstat $path;
        if (!@st) {
            croak "atomic_write_text: cannot lstat $path: $!" unless $!{ENOENT};
            return 0600;   # absent destination: nothing to preserve
        }
        croak "atomic_write_text: refusing to preserve the mode of a symlink: $path"
            if -l _;
        croak "atomic_write_text: mode => 'preserve' needs a regular file at $path"
            unless -f _;
        return $st[2] & 07777 & ~07000;
    }

    # Catches a LEADING-ZERO string: '0600' numifies to DECIMAL 600, so it does
    # not round-trip and is refused rather than silently read in the wrong base.
    # It does NOT catch '600' or '384' — those round-trip, and Perl cannot tell
    # them from the corresponding numbers without B. Stated rather than chased:
    # the guard is a leading-zero guard, which is the mistake an octal literal
    # invites, not a general string check.
    croak "atomic_write_text: mode must be a numeric mode or 'preserve', "
        . "not the string '$requested' (a leading zero is not an octal literal here)"
        if $requested ne $requested + 0;

    croak sprintf("atomic_write_text: mode 0%o has bits outside 07777", $requested)
        if $requested & ~07777;
    croak sprintf("atomic_write_text: mode 0%o sets setuid/setgid/sticky", $requested)
        if $requested & 07000;

    return $requested;
}

# atomic_write_text($path, $blob, %opts) -> dies on error.
# Writes via same-directory temp + rename.
#
# %opts: mode is REQUIRED — either a numeric mode (07777 at most, and none of
# setuid/setgid/sticky) or the string 'preserve', which takes the destination's
# own mode and uses 0600 when the destination is absent. There is no default:
# the old 0644 default was wider than every recorded ceiling, so forgetting
# `mode` silently published a group- and world-readable file. Caller faults
# (an omitted, mistyped or out-of-range mode, and a failed chmod) croak, so the
# reported line is the call site's; the module's own internal invariants —
# mkdir, temp write, temp close, rename — keep plain `die`.
sub atomic_write_text {
    my ($path, $blob, %opts) = @_;
    # `exists`, not truth: mode => 0 is a legal request.
    croak "atomic_write_text: 'mode' is required (a numeric mode, or 'preserve')"
        unless exists $opts{mode};
    my $mode = _resolve_mode($path, $opts{mode});

    my $dir = dirname($path);
    unless (-d $dir) {
        require File::Path;
        File::Path::make_path($dir)
            or die "[CWF] ERROR: cannot mkdir $dir: $!\n";
    }

    my $base = basename($path);
    my $tmp  = File::Temp->new(
        DIR      => $dir,
        TEMPLATE => ".${base}.XXXXXX",
        UNLINK   => 0,
    );
    binmode($tmp, ':raw');
    print {$tmp} $blob
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot write $tmp: $e\n" };
    close $tmp
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot close $tmp: $e\n" };

    # `die`, with this module's existing dialect, like the four sites around it.
    # The design phase had this croaking on the grounds that "the mode came from
    # the caller" — true of the VALUE, but not of the failure: by the time this
    # runs the value has already been validated by _resolve_mode, so a failure
    # here is EPERM or EROFS, an environment fault no caller could have
    # prevented, and the caller's line number explains nothing about it. This
    # phase produced the live counter-example — ten `chmod failed: Read-only
    # file system` events under a sandbox.
    chmod $mode, "$tmp"
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot chmod $tmp: $e\n" };

    rename "$tmp", $path
        or do {
            my $err = $!;
            unlink "$tmp";
            die "[CWF] ERROR: cannot rename $tmp -> $path: $err\n";
        };
    return;
}

# validate_write_path_allowlist($path, \@allowed_prefixes) -> dies on rejection.
# Use when the caller writes content to $path drawn from untrusted data
# (e.g. a JSON manifest). Defends against directory traversal, absolute
# paths into sensitive locations, and manifest tampering.
sub validate_write_path_allowlist {
    my ($path, $allowed) = @_;
    die "[CWF] ERROR: path is undef\n" unless defined $path;
    die "[CWF] ERROR: path is empty\n" unless length $path;
    die "[CWF] ERROR: refusing absolute path: $path\n"
        if $path =~ m{^/};
    die "[CWF] ERROR: refusing path with '..': $path\n"
        if $path =~ m{(?:^|/)\.\.(?:/|$)};

    for my $prefix (@$allowed) {
        return 1 if index($path, $prefix) == 0;
    }
    die "[CWF] ERROR: path does not match any allowed prefix: $path\n";
}

# validate_read_path_allowlist($path) -> dies on rejection.
# Use when the caller reads from a path the invoker has directly chosen
# (e.g. backlog-manager --body-file). The invoker already has shell access;
# restricting which files may be read defends against nothing the
# filesystem doesn't already enforce. Only checks: defined, non-empty,
# exists, readable.
sub validate_read_path_allowlist {
    my ($path) = @_;
    die "[CWF] ERROR: path is undef\n" unless defined $path;
    die "[CWF] ERROR: path is empty\n" unless length $path;
    die "[CWF] ERROR: file does not exist: $path\n" unless -f $path;
    die "[CWF] ERROR: file is not readable: $path\n" unless -r _;
    return 1;
}

# compute_file_sha256($path) -> hex string, or '' if file unreadable.
# Binary-safe; matches CWF::Validate::Security::_sha256.
sub compute_file_sha256 {
    my ($path) = @_;
    open my $fh, '<:raw', $path or return '';
    local $/;
    my $content = <$fh>;
    close $fh;
    return sha256_hex($content);
}

# read_file_raw($path) -> binary scalar of file content, or dies.
sub read_file_raw {
    my ($path) = @_;
    open my $fh, '<:raw', $path
        or die "[CWF] ERROR: cannot open $path: $!\n";
    local $/;
    my $blob = <$fh>;
    close $fh;
    return $blob;
}

1;
