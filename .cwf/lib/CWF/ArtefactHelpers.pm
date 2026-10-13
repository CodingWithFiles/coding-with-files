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
    compute_file_sha256
    read_file_raw
    begin_review_run
    record_identity
    record_digest
    claude_targets_unwritable
    claude_targets_message
    stage
    stage_refusal
    one_line
);

# read_json_file($path) -> decoded JSON ref, or dies on error.
# Not ->utf8, deliberately: non-ASCII arrives as one Latin-1 character per
# octet, which its callers write back unchanged. It is not the reader for
# atomic_write_json output, which is UTF-8 and read with ->utf8.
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
    my $encoder = JSON::PP->new->utf8->pretty->indent_length(2)->canonical;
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
# $blob is OCTETS: the caller encodes (Encode::encode('UTF-8', ...)). It is
# printed :raw, so a decoded string with a code point above 0xFF would be
# written as Perl's internal bytes with only a "Wide character" warning; that
# is refused here instead. Characters in 0x80-0xFF cannot be told apart from
# octets, so encoding those stays the caller's job.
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
    utf8::downgrade(my $octets = $blob, 1)
        or croak "atomic_write_text: content for $path is not bytes; encode it first";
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

    # `die`, with this module's existing dialect, like the four sites around it.
    # The design phase had this croaking on the grounds that "the mode came from
    # the caller" — true of the VALUE, but not of the failure: by the time this
    # runs the value has already been validated by _resolve_mode, so a failure
    # here is EPERM or EROFS, an environment fault no caller could have
    # prevented, and the caller's line number explains nothing about it. This
    # phase produced the live counter-example — ten `chmod failed: Read-only
    # file system` events under a sandbox.
    #
    # ON THE HANDLE (fchmod), before close, never by name: the temp name sits in
    # a directory another same-uid process may write, and a name swapped for a
    # symlink would carry a by-path chmod to any file that uid owns — reachable
    # from the unsandboxed hooks (Task 281 round-3 security review).
    chmod $mode, $tmp
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot chmod $tmp: $e\n" };
    close $tmp
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot close $tmp: $e\n" };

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

# --- The record binding, in one place (Task 302.2) ---------------------------
#
# record_identity($num, $letter) -> "task <num> phase <letter>", or undef.
# record_digest($identity, \@lines) -> the first 12 hex of sha256 over the
# identity and the lines (terminators already removed), joined with "\n".
#
# ONE COMPOSER AND ONE DIGEST for every digest-bound record: the code-review
# disposition, a round's `round` file and the records after it. Lifted out of
# CWF::TaskState::_disposition_digest unchanged, so every sealed disposition
# still verifies; a second digest would let two records disagree about what
# "bound to this task and phase" means.
#
# The identity is validated here rather than trusted: it is what makes a record
# copied into another task's or phase's directory fail to verify. The number by
# CWF::TaskPath's task-number rule, the one every task path is held to.
sub record_identity {
    my ($num, $letter) = @_;
    require CWF::TaskPath;
    return undef unless defined $num && $num =~ /\A$CWF::TaskPath::TASK_NUM_RE\z/aa;
    return undef unless defined $letter && $letter =~ /\A[a-j]\z/aa;
    return "task $num phase $letter";
}

# A missing identity hashing as empty would silently re-admit a transplanted
# record, which is the attack the binding exists to detect, so it croaks.
#
# EACH PIECE ENCODED ON ITS OWN, never the joined buffer. The lines may be bytes
# (a raw read) while the identity carries the UTF-8 flag (a path from @ARGV under
# -CA): joining them first upgrades the bytes as Latin-1, and the em dash in a
# heading is then hashed double-encoded — so the same record would verify in one
# process and not in another.
sub record_digest {
    my ($identity, $lines) = @_;
    croak 'record_digest: identity is required'
        unless defined $identity && length $identity;
    croak 'record_digest: lines must be an arrayref' unless ref $lines eq 'ARRAY';
    my $buf = join "\n",
              map { my $s = $_; utf8::encode($s) if utf8::is_utf8($s); $s }
              $identity, @$lines;
    return substr(sha256_hex($buf), 0, 12);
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

# claude_targets_unwritable($git_root, @rel) -> list of [rel, reason] pairs.
#
# Preflight for writers under `.claude/`: Claude Code's Bash-tool sandbox
# bind-mounts settings.json, skills/ and agents/ read-only, so a write there fails part-way
# through an install or update. Empty list = every target can be written.
#
# Twin of the loop in scripts/install.bash check_prerequisites; the rules and
# their order must stay identical in both.
sub claude_targets_unwritable {
    my ($git_root, @rel) = @_;
    # The default -w reads mode bits only and passes a read-only mount.
    use filetest 'access';
    my @bad;
    for my $rel (@rel) {
        my $abs = "$git_root/$rel";
        if (-l $abs) {
            # A linked target would be written through, so it is not ours to write.
            push @bad, [$rel, 'is a symlink'];
            next;
        }
        if (lstat $abs) {
            my $want_file = basename($rel) eq 'settings.json';
            if ($want_file ? !-f _ : !-d _) {
                push @bad, [$rel, $want_file ? 'is not a regular file' : 'is not a directory'];
                next;
            }
            push @bad, [$rel, 'not writable'] unless -w $abs;
            next;
        }
        my $anc = dirname($abs);
        $anc = dirname($anc) while !-e $anc && length($anc) > length($git_root);
        push @bad, [$rel, 'cannot be created'] unless -d $anc && -w $anc;
    }
    return @bad;
}

# claude_targets_message(@pairs) -> the refusal text for claude_targets_unwritable:
# one remedy per cause present, in a fixed order, since re-running outside the sandbox cures only a
# read-only target. Twin of the message in scripts/install.bash; keep the text identical.
my %CLAUDE_TARGET_REMEDY = (
    'is a symlink' =>
        "A symlink: replace it with the real file or directory; CwF does not write through links.",
    'is not a regular file' =>
        "Wrong kind: move it aside (settings.json must be a file; skills, rules and agents directories).",
    'not writable' =>
        "Read-only: if Claude Code's Bash-tool sandbox protects it, re-run this same command from your own terminal, outside Claude Code; otherwise make it writable and re-run.",
);
$CLAUDE_TARGET_REMEDY{'is not a directory'} = $CLAUDE_TARGET_REMEDY{'is not a regular file'};
$CLAUDE_TARGET_REMEDY{'cannot be created'}  = $CLAUDE_TARGET_REMEDY{'not writable'};

sub claude_targets_message {
    my (@pairs) = @_;
    my $list = join "\n", map {
        (my $q = $_->[0]) =~ s/'/'\\''/g;
        "  '$q' ($_->[1])";
    } @pairs;
    my %present = map { $CLAUDE_TARGET_REMEDY{$_->[1]} => 1 } @pairs;
    my @remedies = grep { $present{$_} } @CLAUDE_TARGET_REMEDY{
        'is a symlink', 'is not a regular file', 'not writable'};
    return "[CWF] ERROR: cannot write under .claude/:\n"
        . "$list\n"
        . join('', map { "$_\n" } @remedies)
        . "Nothing was changed.\n";
}

# --- The review run boundary, in one place (Task 273) -----------------------
#
# WHY THIS IS HERE AND NOT IN CWF::Common. Both callers already import
# atomic_write_text from this module, and ArtefactHelpers may `use CWF::Common`
# without a cycle; putting it in Common would drag File::Temp and this module's
# write path into a module whose whole discipline is core-only and dependency-
# free. The marker CONTRACT stays in Common — this is only the procedure.
#
# WHY IT IS FACTORED AT ALL. security-review-changeset and plan-mechanical-check
# each owned a near-identical copy: same opendir/readdir/anchored match, same
# symlink-skip and ENOENT-tolerant unlink, same warn-and-exit posture, same
# atomic_write_text marker write. Task 273 would have applied three more
# parallel edits to each. It also makes the boundary testable under a localised
# $CWF::Common::SCRATCH_BASE instead of only by invoking a live helper — which
# is not a nicety: Task 272 destroyed five real reviewer reports with a test
# that invoked one of these helpers for real.
#
# begin_review_run(%args):
#   family      => 'changeset' | 'plan'      (required)
#   task        => the task number            (required)
#   phase       => the workflow step / plan type (required)
#   scratch     => the per-task scratch leaf  (required)
#   rev         => 40-hex identity of the bytes under review (optional)
#   end         => 40-hex end tree E the run reviews (optional)
#   masked      => 64-hex masked plan identity (optional; plan family, Task 302.2)
#   extra_sweep => arrayref of extra leaf basenames to remove
#   now         => override for the run epoch (tests)
#
# Returns ($run_id, undef, \%marker) on success — %marker as parse_run_marker
# returns it — or (undef, $reason). Does NOT exit or
# warn: the two callers differ in their diagnostics wording and both already own
# an exit-1 posture, so the decision stays with them.
#
# THREE JOBS, in this order:
#   1. Compact — never truncate — the launch ledger in the scratch PARENT.
#   2. Reset this family's capture record to empty (Task 281).
#   3. Write this family's marker with a freshly minted run id.
#
# IT NO LONGER REMOVES REPORTS (Task 277). It used to sweep this phase's reports
# from the leaf first. That sweep was a backstop for a property Task 273 already
# provides non-destructively: classify_dir dates every report against the run
# epoch, so a previous round's report is excluded from this round's record
# whether or not it is still on disk. Deleting it as well only bought a window —
# from here until the new round's reports land — in which the previous round's
# work is gone and nothing has replaced it. Three rounds of real reviewer output
# were lost in that window before it was removed. `extra_sweep` still removes
# what it names; those are changeset artefacts, not reports.
#
# SAFE HERE BECAUSE the reports sit under a 0700 scratch PARENT that CwF created
# through the mkdir-then-lstat-recheck triad, and each report is written 0600 —
# so a report left in place is exposed to the same uid and no one else. State it
# that way and not more strongly: the triad in `CWF::Common::_scratch_levels`
# covers $SCRATCH_BASE and the `cwf<dashed-root>` parent, NOT the task leaf,
# which is a plain `mkdir(0700)` behind a `-d` test; and `_scratch_levels`
# deliberately does not clamp a parent it did not create. The bound is the
# parent's mode, not a leaf-level recheck.
#
# Nothing in CwF removes these files any more, and no reaper was added, so they
# accumulate for the life of the scratch tree. That is the accepted posture —
# losing them is what this task exists to stop — and this comment is where a
# future reader will look for both halves of it.
#
# Step 1 is the one that is easy to get wrong, and getting it wrong is silent.
# Truncating the ledger here would erase the start-time record of every reviewer
# still running from the PREVIOUS run — which is the only evidence that a
# straggler's report belongs to that run and not this one. The `foreign-run`
# refusal would then be reachable only from planted test fixtures, and the bug
# this task exists to fix would remain, with a passing suite over it.
sub begin_review_run {
    my (%args) = @_;
    for my $k (qw(family task phase scratch)) {
        croak "begin_review_run: '$k' is required" unless defined $args{$k};
    }
    require CWF::Common;

    my $spec = $CWF::Common::RUN_MARKER{ $args{family} }
        or return (undef, "unknown family '$args{family}'");

    # --- 0. Remove only what the caller NAMED --------------------------------
    # No enumeration of the leaf any more (Task 277): reports stay. These are
    # the caller's own artefacts — security-review-changeset's doc-scoped
    # changeset — and a caller that names a file has already decided it is
    # regenerating it.
    #
    # The scratch leaf is still required to exist, which the sweep's opendir
    # used to establish incidentally. It is checked directly rather than by
    # enumerating a directory this sub no longer reads.
    unless (-d $args{scratch} && !-l $args{scratch}) {
        return (undef, "cannot read scratch dir $args{scratch}: not a directory");
    }
    for my $name (@{ $args{extra_sweep} || [] }) {
        # "stale report" is the wording both callers' existing diagnostics
        # already used, and t/security-review-changeset.t TC-11 pins it.
        my $err = _unlink_guarded("$args{scratch}/$name", 'stale report');
        return (undef, $err) if defined $err;
    }

    # --- 1. Compact the ledger ---------------------------------------------
    my $compact_err = _compact_ledger($args{now});
    return (undef, $compact_err) if defined $compact_err;

    # --- 2. Write the marker ------------------------------------------------
    # A phase outside this family's admitted set is NOT an error: the run
    # boundary is only meaningful for the phases that launch a reviewer MAP, and
    # every other workflow step legitimately runs this code with nothing to
    # mark. It returns success with no run id, and the caller carries on.
    return (undef, undef) unless $spec->{phases}{ $args{phase} };

    my ($marker, $merr) = CWF::Common::run_marker_path($args{family});
    return (undef, "scratch parent unavailable ($merr)") unless defined $marker;

    my $run = CWF::Common::mint_run_id();
    # `rev` is passed through, never re-derived. Each caller knows what its own
    # reviewers were handed — a git anchor sha for the changeset family, a
    # hash-object name for the plan family — and re-deriving it downstream at
    # preserve time would date the report against bytes nobody reviewed. Absent
    # is not an error here; it becomes a `no-rev` refusal at preserve time.
    # `end` (the changeset family's reviewed end tree) and `masked` (the plan
    # family's masked plan identity) are passed through likewise.
    my ($text, $terr) = CWF::Common::run_marker_text(
        task => $args{task}, phase => $args{phase}, run => $run,
        (defined $args{rev} ? (rev => $args{rev}) : ()),
        (defined $args{end} ? (end => $args{end}) : ()),
        (defined $args{masked} ? (masked => $args{masked}) : ()),
    );
    return (undef, "cannot form run marker ($terr)") unless defined $text;

    # --- 2a. Reset this family's capture record to EMPTY (Task 281) ---------
    # Only the current run's lines are ever read, so there is nothing to keep;
    # an empty file rather than none makes a record that is missing mid-run a
    # signal in itself. AFTER the marker text is known to be valid — a run start
    # that fails there must leave the previous run's record, or its genuine
    # reports read as plants — and BEFORE the marker is written, so no capture of
    # the new run can append to a file this then empties. atomic_write_text
    # replaces a planted symlink rather than writing through it, as below.
    my ($record, $cerr) = CWF::Common::capture_record_path($args{family});
    return (undef, "scratch parent unavailable ($cerr)") unless defined $record;
    unless (eval { atomic_write_text($record, '', mode => 0600); 1 }) {
        my $e = $@ || 'unknown error';
        chomp $e;
        return (undef, "cannot reset capture record $record: $e");
    }

    # atomic_write_text, not a hand-rolled sysopen: its same-dir temp + rename
    # REPLACES a pre-planted symlink rather than writing through one, and a
    # partial write here would leave a truncated marker that every reader would
    # then parse. The marker must appear whole or not at all.
    unless (eval { atomic_write_text($marker, $text, mode => 0600); 1 }) {
        my $e = $@ || 'unknown error';
        chomp $e;
        # The record is now empty but the previous run's marker still stands, so
        # that run's genuine reports would read as plants. Removing the record
        # turns that into "provenance unknown", which is never evidence of one.
        unlink $record or $!{ENOENT}
            or $e .= "; could not remove the emptied capture record ($!)";
        return (undef, "cannot write run marker $marker: $e");
    }
    # The marker as written, parsed by the one grammar, so a caller that needs
    # its epoch or rev (the producer's keepalive key) never re-parses the run id.
    return ($run, undef, scalar CWF::Common::parse_run_marker($text));
}

# Remove one path, never through a symlink, tolerating an already-absent file.
# Returns undef on success or a message on any other errno — "already gone" is
# the desired end state, anything else means the sweep did not happen and the
# caller must not proceed as though it had.
sub _unlink_guarded {
    my ($path, $what) = @_;
    $what = defined $what ? "$what " : '';
    return undef if -l $path;               # never unlink through a planted symlink
    return undef if unlink $path;
    return undef if $!{ENOENT};
    return "cannot remove $what$path: $!";
}

# Drop ledger entries whose own run epoch is outside RUN_MARKER_TTL; keep the
# rest. Returns undef on success or a message.
#
# Entries are dated by the run id they carry, not by the file's mtime: the file
# is appended to by every launch, so its mtime says nothing about any individual
# entry.
sub _compact_ledger {
    my ($now_opt) = @_;
    my ($path, $perr) = CWF::Common::run_ledger_path();
    # No usable scratch parent means there is no ledger to compact. That is not
    # a run-boundary failure — the marker write below will fail on the same
    # cause and report it with the detail this has no access to.
    return undef unless defined $path;

    my ($entries, $rerr) = CWF::Common::read_ledger($path);
    unless ($entries) {
        return undef if $rerr eq 'absent';          # first run of the session
        # A ledger that cannot be read cannot be compacted, and leaving an
        # unreadable one in place would make every stop this run `unledgered`
        # (fail-open) for as long as it survives. Remove it — guarded, since
        # this is the scratch PARENT, where scratch_parent() has done pure
        # string arithmetic and no filesystem checking. read_ledger has already
        # refused to FOLLOW a symlink; _unlink_guarded refuses to delete
        # through one.
        return _unlink_guarded($path, 'ledger');
    }

    my $now = defined $now_opt ? $now_opt : time;
    my $kept = '';
    for my $id (sort keys %$entries) {
        my $age = $now - $entries->{$id}{epoch};
        next if $age > CWF::Common::RUN_MARKER_TTL() || $age < 0;
        my ($line, $lerr) = CWF::Common::ledger_entry_text($id, $entries->{$id}{run});
        # Unreachable via read_ledger, which validates both fields on the way
        # in; asserted rather than assumed because this rewrites the file.
        return (defined $lerr ? "ledger entry became invalid ($lerr)" : 'ledger entry became invalid')
            unless defined $line;
        $kept .= $line;
    }
    # Nothing to drop: leave the file, and its inode, alone. An unreadable
    # current value compares unequal and falls through to the rewrite, which is
    # the safe direction.
    my $current = _ledger_bytes($path);
    return undef if defined $current && $kept eq $current;

    if ($kept eq '') {
        return _unlink_guarded($path, 'ledger');
    }
    # Same-dir temp + rename, so a concurrent SubagentStart append either lands
    # in the old inode (and is lost) or after the rename (and survives). The
    # window is the run boundary itself, before any reviewer of THIS run has
    # been launched, which is the one moment no append is expected.
    unless (eval { atomic_write_text($path, $kept, mode => 0600); 1 }) {
        my $e = $@ || 'unknown error';
        chomp $e;
        return "cannot compact ledger $path: $e";
    }
    return undef;
}

# The ledger's current bytes, or a value that can never equal a rewrite, so the
# "nothing changed" short-circuit above fails safe towards rewriting.
sub _ledger_bytes {
    my ($path) = @_;
    open(my $fh, '<:encoding(UTF-8)', $path) or return undef;
    local $/;
    my $t = <$fh>;
    close $fh;
    return $t;
}

# `git add` the paths and ask the index which of them it now holds:
# { in_index => {rel => 1}, add_ok, add_status, add_err }, or
# { probe_failed => <exit> } when the probe could not run, so the staging can be
# confirmed neither way. Run from the repository root; paths are repo-relative or
# absolute within it. Lifted from review-report-preserve (Task 302.4) so the
# finding-resolution helper stages through the same checks.
#
# THE ADD'S EXIT STATUS IS CAPTURED, and it selects between two causes rather
# than short-circuiting: `git add` can fail on one pathspec having staged others,
# so the per-path verification is still the authority. The status only decides
# what to CALL a path that did not make it (stage_refusal).
#
# THE INDEX ORACLE IS `git ls-files`, NOT `git status --porcelain`: porcelain
# emits nothing for a tracked, committed, unmodified path, so a re-run after the
# checkpoint commit would read every committed path as not staged.
sub stage {
    my @paths = @_;
    require CWF::Common;
    my ($add_status, $add_err) = _git_add_with_lock_retry(\@paths);
    my ($out, $probe_status) = CWF::Common::capture_git({ stderr => 'discard' },
        '--literal-pathspecs', 'ls-files', '-z', '--', @paths);
    return { probe_failed => $probe_status // 'abnormally' }
        unless defined $probe_status && $probe_status == 0;
    return { in_index   => { map { $_ => 1 } grep { length } split /\0/, $out // '' },
             add_ok     => defined $add_status && $add_status == 0,
             add_status => $add_status, add_err => $add_err };
}

# A path stage() did not find in the index: ($cause, $detail).
sub stage_refusal {
    my ($rel, $st) = @_;
    return ('not-staged', "$rel: `git add` reported success but the path is not in the index")
        if $st->{add_ok};
    return ('stage-failed', "$rel: `git add` exited "
          . ($st->{add_status} // 'abnormally') . ' — it never ran to completion'
          . (defined $st->{add_err} && length $st->{add_err}
             ? ': ' . one_line($st->{add_err}) : ''));
}

# `git add` the paths, retrying ONCE after a one-second pause if — and only if —
# the failure was `index.lock` contention. Another git process holding the lock
# is routine here (the harness runs git in the background). Narrow on purpose:
# only a matched lock message, one retry, no pre-emptive sleep.
#
# stderr is MERGED, not discarded: `git add` writes nothing to stdout, so the
# merged capture is exactly the diagnostic, and it is the only thing that can
# tell lock contention from a real failure. LC_ALL=C pins the child's wording,
# since git translates these messages and capture_git does not scrub LC_ALL.
#
# Returns ($status, $stderr).
sub _git_add_with_lock_retry {
    my ($paths) = @_;
    for my $attempt (1, 2) {
        my ($err, $status) = CWF::Common::capture_git(
            { env => { LC_ALL => 'C' }, stderr => 'merge' }, '--literal-pathspecs', 'add', '--', @$paths);
        return ($status, $err) if defined $status && $status == 0;
        return ($status, $err) if $attempt == 2;
        return ($status, $err)
            unless defined $err && $err =~ /index\.lock|Unable to create.*\.lock|another git process/i;
        sleep 1;
    }
}

# Collapse a captured diagnostic to one line for a single-line refusal message.
# Control bytes are STRIPPED: the result reaches a terminal and a transcript.
sub one_line {
    my ($text) = @_;
    $text = '' unless defined $text;
    $text =~ s/[\x00-\x1f\x7f]/ /g;
    $text =~ s/\s+/ /g;
    $text =~ s/\A\s+|\s+\z//g;
    return length($text) > 200 ? substr($text, 0, 197) . '...' : $text;
}

1;
