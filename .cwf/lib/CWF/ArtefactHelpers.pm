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
use Errno ();          # populates %! for the ENOENT tests below
use Digest::SHA qw(sha256_hex);
use File::Basename qw(dirname basename);
use CWF::IO qw(encode_text read_bytes read_text write_bytes);
use CWF::Common ();

# Lock bounds for the run boundary's compactions, in seconds (Task 318, D5);
# a test sets them sub-second.
our $LEDGER_COMPACT_BOUND  = 5;
our $CAPTURE_COMPACT_BOUND = 5;

# read_json_file, atomic_write_json, atomic_write_text and read_file_raw moved
# into CWF::IO (read_json, write_json, write_bytes, read_bytes; Task 303.1.2).
our @EXPORT_OK = qw(
    validate_write_path_allowlist
    compute_file_sha256
    begin_review_run
    unlink_guarded
    record_identity
    record_digest
    claude_targets_unwritable
    claude_targets_message
    stage
    stage_refusal
    one_line
);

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

# compute_file_sha256($path, %o) -> hex string, or '' if file unreadable.
# Binary-safe; %o goes to read_bytes (follow => 1 hashes a symlink's target).
# The one file digest: the validator, fix-security and the install pin use it.
sub compute_file_sha256 {
    my ($path, %o) = @_;
    my ($content) = read_bytes($path, %o);
    return defined $content ? sha256_hex($content) : '';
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
              map { utf8::is_utf8($_) ? encode_text($_, 'a record line') : $_ }
              $identity, @$lines;
    return substr(sha256_hex($buf), 0, 12);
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
        "  " . CWF::Common::shell_quote($_->[0]) . " ($_->[1])";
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
# WHY THIS IS HERE AND NOT IN CWF::Common. ArtefactHelpers may `use
# CWF::Common` without a cycle, and the procedure is the callers' rather than
# the marker's. The marker CONTRACT stays in Common — this is only the procedure.
#
# WHY IT IS FACTORED AT ALL. security-review-changeset and plan-mechanical-check
# each owned a near-identical copy: same opendir/readdir/anchored match, same
# symlink-skip and ENOENT-tolerant unlink, same warn-and-exit posture, same
# write_bytes marker write. Task 273 would have applied three more
# parallel edits to each. It also makes the boundary testable under a localised
# $CWF::Common::SCRATCH_BASE instead of only by invoking a live helper — which
# is not a nicety: Task 272 destroyed five real reviewer reports with a test
# that invoked one of these helpers for real.
#
# begin_review_run(%args):
#   family      => 'changeset' | 'plan'      (required)
#   task        => the task number            (required)
#   phase       => the phase stem / plan type (required)
#   scratch     => the per-task scratch leaf  (required)
#   rev         => 40-hex identity of the bytes under review (optional)
#   end         => 40-hex end tree E the run reviews (optional)
#   masked      => 64-hex masked plan identity (optional; plan family, Task 302.2)
#   head        => 40-hex HEAD commit read before E was built (optional; Task 305)
#   extra_sweep => arrayref of extra leaf basenames to remove
#   now         => override for the compaction clock (tests)
#   log         => \&code for the boundary's log lines (tests); default the
#                  capture diagnostics log
#
# Returns ($run_id, undef, \%marker) on success — %marker as parse_run_marker
# returns it — or (undef, $reason). Does NOT exit or
# warn: the two callers differ in their diagnostics wording and both already own
# an exit-1 posture, so the decision stays with them.
#
# FOUR JOBS, in this order (Task 318):
#   1. Compact — never truncate — the launch ledger in the scratch PARENT, by
#      REVIEW_RETENTION, under the ledger lock held exclusive.
#   2. Under this family's capture lock held exclusive: compact its capture
#      record by the same retention (never reset it), and sweep run
#      directories older than retention (CWF::ReportPreserve::sweep_runs).
#   3. Archive the new marker in its run directory; a failed archive fails the
#      boundary, as a bad marker text does.
#   4. Write this family's marker with a freshly minted run id.
#
# A lock that times out skips that compaction, logged; it never rewrites
# unlocked. An unusable lock file is replaced once (CWF::Common::review_lock).
# Compaction never drops a line younger than retention to meet
# $RECORD_MAX_BYTES; it logs the size instead.
#
# THE ONE REAPER. Task 277 left no reaper; held reports (Task 318) need one, so
# run directories are removed at retention, each held report logged. Reports in
# the task scratch leaf are still never removed here.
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
# straggler's report belongs to that run and not this one. Holding a late report
# (Task 318) would then be reachable only from planted test fixtures, and the
# straggler would be captured into the wrong round, with a passing suite over it.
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
        my $err = unlink_guarded("$args{scratch}/$name", 'stale report');
        return (undef, $err) if defined $err;
    }

    my $now = defined $args{now} ? $args{now} : time;
    my $log = $args{log}
        // sub { require CWF::ReviewCapture; CWF::ReviewCapture::diag("run boundary: $_[0]") };

    # --- 1. Compact the ledger ---------------------------------------------
    my ($llock) = CWF::Common::run_ledger_lock_path();
    if (defined $llock) {
        my $compact_err;
        my ($got) = CWF::Common::review_lock($llock, 'ex', $LEDGER_COMPACT_BOUND,
                                             sub { $compact_err = _compact_ledger($now, $log) }, $log);
        $log->('ledger compaction skipped: its lock is held') if $got eq 'timeout';
        return (undef, $compact_err) if defined $compact_err;
    }

    # --- 2. Write the marker ------------------------------------------------
    # A phase outside this family's admitted set is NOT an error: the run
    # boundary is only meaningful for the phases that launch a reviewer MAP, and
    # every other phase legitimately runs this code with nothing to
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
        (defined $args{head} ? (head => $args{head}) : ()),
    );
    return (undef, "cannot form run marker ($terr)") unless defined $text;

    # --- 2. Compact this family's capture record, sweep run directories -----
    # COMPACTED, NEVER RESET (Task 318, D3): a held report's line must survive
    # later boundaries, or the refresh would read it as a plant. A record that
    # is absent is created empty, as before.
    my ($record, $cerr) = CWF::Common::capture_record_path($args{family});
    return (undef, "scratch parent unavailable ($cerr)") unless defined $record;
    my ($clock, $lerr) = CWF::Common::capture_lock_path($args{family});
    return (undef, "scratch parent unavailable ($lerr)") unless defined $clock;
    my $record_err;
    my ($got) = CWF::Common::review_lock($clock, 'ex', $CAPTURE_COMPACT_BOUND, sub {
        $record_err = _compact_lines($record, $now, $log, "$args{family} capture record",
                                     create => 1);
        require CWF::ReportPreserve;
        CWF::ReportPreserve::sweep_runs($now, log => $log);
    }, $log);
    $log->("$args{family} capture-record compaction skipped: its lock is held")
        if $got eq 'timeout';
    return (undef, $record_err) if defined $record_err;

    # --- 3. Archive the marker in its run directory ------------------------
    require CWF::ReportPreserve;
    my ($archived, $aerr) = CWF::ReportPreserve::archive_marker($run, $text);
    return (undef, "cannot archive run marker for run $run: $aerr") unless $archived;

    # --- 4. Write the marker -----------------------------------------------
    # write_bytes, not a hand-rolled sysopen: its same-dir temp + rename
    # REPLACES a pre-planted symlink rather than writing through one, and a
    # partial write here would leave a truncated marker that every reader would
    # then parse. The marker must appear whole or not at all. A failure leaves
    # the capture record as it is: nothing here emptied it.
    $log->("the $args{family} run marker $marker was a symlink — replaced") if -l $marker;
    unless (eval { write_bytes($marker, $text, mode => 0600); 1 }) {
        my $e = $@ || 'unknown error';
        chomp $e;
        return (undef, "cannot write run marker $marker: $e");
    }
    # The marker as written, parsed by the one grammar, so a caller that needs
    # its epoch or rev (the producer's keepalive key) never re-parses the run id.
    return ($run, undef, scalar CWF::Common::parse_run_marker($text));
}

# Remove one path, never through a symlink, tolerating an already-absent file.
# Returns undef when the path is gone, or a message otherwise — "already gone"
# is the desired end state; a symlink left in place, or any other errno, means
# the sweep did not happen and the caller must not proceed as though it had.
sub unlink_guarded {
    my ($path, $what) = @_;
    $what = defined $what ? "$what " : '';
    # Never unlink through a planted symlink, and never report it removed.
    return "cannot remove $what$path: it is a symlink, left in place" if -l $path;
    return undef if unlink $path;
    return undef if $!{ENOENT};
    return "cannot remove $what$path: $!";
}

# Drop the reviewers none of whose lines is within REVIEW_RETENTION; keep the
# rest whole (see _compact_lines). Runs under the ledger lock held exclusive, so a
# launch's append (shared) cannot land in the old inode and be lost: it waits,
# or appends unlocked after its bound and logs that it may be. Returns undef on
# success or a message.
#
# Entries are dated by the run id they carry, not by the file's mtime: the file
# is appended to by every launch, so its mtime says nothing about any individual
# entry.
sub _compact_ledger {
    my ($now, $log) = @_;
    my ($path, $perr) = CWF::Common::run_ledger_path();
    # No usable scratch parent means there is no ledger to compact. That is not
    # a run-boundary failure — the marker write below will fail on the same
    # cause and report it with the detail this has no access to.
    return undef unless defined $path;

    my ($entries, $rerr) = CWF::Common::read_ledger($path);
    # Over the size bound is not damage: compaction is what brings it back, by
    # line, never by dropping a young one.
    return _compact_lines($path, $now, $log, 'ledger')
        if !$entries && $rerr eq 'oversize';
    unless ($entries) {
        return undef if $rerr eq 'absent';          # first run of the session
        # A ledger that cannot be read cannot be compacted, and leaving an
        # unreadable one in place would make every stop this run `unledgered`
        # (fail-open) for as long as it survives. Remove it — guarded, since
        # this is the scratch PARENT, where scratch_parent() has done pure
        # string arithmetic and no filesystem checking. read_ledger has already
        # refused to FOLLOW a symlink; unlink_guarded refuses to delete
        # through one.
        $log->("the launch ledger was unreadable ($rerr) — deleted; reviewers "
             . 'launched before this boundary read as unledgered');
        return unlink_guarded($path, 'ledger');
    }
    return _compact_lines($path, $now, $log, 'ledger');
}

# Keep the lines of $path whose `run=` id's epoch is within REVIEW_RETENTION
# of $now (and not future-dated); drop the rest. A line that starts with an
# `agent_id` (the ledger's) is kept while any line of that id is: dropping a
# launch line alone would leave the reviewer's resume line to read as its launch
# (Task 348). The caller holds the file's lock exclusive. A line with no run id is
# dropped: neither file has any other kind. Never drops a young line to meet
# $RECORD_MAX_BYTES: over it, the size is logged. create => 1 makes an absent file
# empty (the capture record).
# Returns undef on success or a message.
sub _compact_lines {
    my ($path, $now, $log, $what, %opt) = @_;
    my ($current, $why) = read_text($path);
    my $repair = !defined $current && $why ne 'absent';
    unless (defined $current) {
        return undef unless $opt{create};
        # A record that cannot be read (a symlink, a FIFO, a byte that is not
        # UTF-8) would leave every capture's provenance unknown until removed
        # by hand: replace it, empty, and say so. It has no readable young
        # lines to lose. A directory there fails the write, and the boundary.
        $log->("the $what was unusable ($why) — replaced with an empty one; reports "
             . 'captured before this boundary read as provenance unknown')
            unless $why eq 'absent';
        $current = '';
    }
    my (@lines, %live);
    for my $line (split /^/m, $current) {
        my ($run) = $line =~ /(?:\A|\s)run=(\S+)/;
        next unless CWF::Common::is_run_id($run);
        my ($epoch) = $run =~ /\A([0-9]+)-/;
        my $age = $now - $epoch;
        my $key = $line =~ /\Aagent_id=(\S+)/ ? $1 : $line;
        $live{$key} = 1 if $age >= 0 && $age <= CWF::Common::REVIEW_RETENTION();
        $line .= "\n" unless $line =~ /\n\z/;
        push @lines, [$line, $key];
    }
    my $kept = join '', map { $_->[0] } grep { $live{$_->[1]} } @lines;
    $log->("the $what holds " . length($kept) . ' bytes of lines younger than retention, over '
         . "its $CWF::Common::RECORD_MAX_BYTES-byte read bound; none was dropped")
        if length($kept) > $CWF::Common::RECORD_MAX_BYTES;
    # Nothing to drop: leave the file, and its inode, alone.
    return undef if $kept eq $current && -e $path && !$repair;
    # An emptied ledger goes, as before; the record stays, empty.
    return unlink_guarded($path, $what) if $kept eq '' && !$opt{create};
    unless (eval { write_bytes($path, $kept, mode => 0600); 1 }) {
        my $e = $@ || 'unknown error';
        chomp $e;
        return "cannot compact $what $path: $e";
    }
    return undef;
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
    return git_with_lock_retry({}, '--literal-pathspecs', 'add', '--', @$paths);
}

# The same retry for any git command: %$opt goes to capture_git (chdir, a
# further env), stdout merged with stderr. Returns ($status, $output).
sub git_with_lock_retry {
    my ($opt, @args) = @_;
    for my $attempt (1, 2) {
        my ($err, $status) = CWF::Common::capture_git(
            { %$opt, env => { %{ $opt->{env} // {} }, LC_ALL => 'C' }, stderr => 'merge' }, @args);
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
