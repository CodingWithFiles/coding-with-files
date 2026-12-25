package CWF::IO;
#
# CWF::IO - the one owner of file, stream and process I/O in CwF Perl (Task 303.1).
#
# Text is characters inside a process and UTF-8 bytes outside it, and the
# conversion happens here and nowhere else: decode_text and encode_text are the
# only encode/decode calls in CwF Perl. Paths are bytes end to end; a path is
# shown to a person through display and handed to a program through print_bytes.
#
# Depends on no other CwF module, so CWF::Common -> CWF::IO is one-way.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Carp ();
use Encode ();
# Loaded where used, not here: most scripts touch a fraction of this module,
# and start-up time is paid on every hook and helper run (NFR1).

our @EXPORT_OK = qw(
    init_script
    read_bytes read_text read_json decode_json_text read_context_block each_line
    is_content_fault is_exposed is_not_object is_json_bool is_str is_answered read_stdin_bytes read_stdin_line read_tty_line
    confirm_typed
    write_bytes write_text write_json append_text
    with_flock
    capture_cmd run_quiet call_in_child print_bytes
    decode_text encode_text display
    pod_usage
);

# A character that can break a line for some reader. CWF::Common re-exports it.
our $LINE_BREAKING = qr/[\p{Cc}\p{Zl}\p{Zp}]/;

# A character a reader cannot see, that reorders the text around it, or that has
# no meaning yet. For DECODED characters only: on raw UTF-8 bytes it misses every
# character it exists to refuse. \p{Cn} follows Perl's Unicode version, so a
# character assigned later is refused here until then: it fails closed.
# CWF::Common re-exports it.
our $INVISIBLE_OR_UNASSIGNED = qr/[\p{Cf}\p{Default_Ignorable_Code_Point}\p{Co}\p{Cn}]/;

# --- Channels ---------------------------------------------------------------

# init_script() — the first call of every script, after its `use` lines.
#
# Sets STDOUT and STDERR to UTF-8 and STDIN to raw bytes, replacing whatever
# -CS or the locale gave them, and returns @ARGV to bytes if perl decoded it
# (-CA under a UTF-8 locale). Checks nothing it could fail on: a hook calls it
# before its own malformed-input handling, so it must not be able to die.
sub init_script {
    binmode STDOUT, ':raw:encoding(UTF-8)';
    binmode STDERR, ':raw:encoding(UTF-8)';
    binmode STDIN,  ':raw';
    for my $arg (@ARGV) {
        utf8::encode($arg) if utf8::is_utf8($arg);
    }
    return;
}

# --- Text conversion --------------------------------------------------------

# decode_text($bytes, $source) -> characters; dies "<source>: not valid UTF-8".
# Strict: a surrogate or a code point above U+10FFFF is refused, not substituted.
sub decode_text {
    my ($bytes, $source) = @_;
    Carp::croak('decode_text: no input') unless defined $bytes;
    $source = 'input' unless defined $source && length $source;
    my $chars = eval {
        Encode::decode('UTF-8', $bytes, Encode::FB_CROAK() | Encode::LEAVE_SRC())
    };
    die display($source) . ": not valid UTF-8\n" unless defined $chars;
    return $chars;
}

# encode_text($chars, $source) -> UTF-8 bytes; dies "<source>: cannot encode as
# UTF-8" on a surrogate or a code point above U+10FFFF rather than substituting.
sub encode_text {
    my ($chars, $source) = @_;
    Carp::croak('encode_text: no input') unless defined $chars;
    $source = 'input' unless defined $source && length $source;
    my $bytes = eval {
        Encode::encode('UTF-8', $chars, Encode::FB_CROAK() | Encode::LEAVE_SRC())
    };
    die display($source) . ": cannot encode as UTF-8\n" unless defined $bytes;
    return $bytes;
}

# display($value) -> characters safe to print for a person.
#
# Bytes are decoded with substitution (a value only shown never decides
# anything); characters are taken as they are. Then everything in $LINE_BREAKING
# and $INVISIBLE_OR_UNASSIGNED is escaped as \x{..}, so an attacker-chosen name
# cannot inject terminal escapes, or hide or reorder what a reviewer sees. Other
# non-ASCII stays readable.
sub display {
    my ($value) = @_;
    return '(undef)' unless defined $value;
    my $chars = utf8::is_utf8($value)
              ? $value
              : Encode::decode('UTF-8', $value, Encode::FB_DEFAULT() | Encode::LEAVE_SRC());
    $chars =~ s/($LINE_BREAKING|$INVISIBLE_OR_UNASSIGNED)/sprintf('\\x{%x}', ord $1)/ge;
    return $chars;
}

# print_bytes($bytes) — bytes for a program, on STDOUT, unchanged.
#
# STDOUT carries an :encoding layer (init_script), which would encode bytes a
# second time. Its buffer is flushed first, so the two streams keep their
# order, and the bytes go out through a raw handle on the same descriptor.
my $RAW_STDOUT;

sub print_bytes {
    my ($bytes) = @_;
    return 1 unless defined $bytes && length $bytes;
    Carp::croak('print_bytes: content is not bytes; encode it first')
        unless utf8::downgrade(my $octets = $bytes, 1);
    STDOUT->flush;
    unless ($RAW_STDOUT && fileno($RAW_STDOUT) == fileno(STDOUT)) {
        open($RAW_STDOUT, '>&=', fileno(STDOUT)) or die "print_bytes: cannot open STDOUT: $!\n";
        binmode $RAW_STDOUT, ':raw';
    }
    my $ok = print {$RAW_STDOUT} $octets;
    return ($RAW_STDOUT->flush && $ok) ? 1 : 0;
}

# --- Reads ------------------------------------------------------------------
#
# Every read returns ($value, undef, \@stat) or (undef, $why, undef, $detail),
# and croaks when not called in list context, so a scalar call cannot read a
# failure, or undef, as content. $why is one of
#
#   absent        no such name
#   symlink       the name is a symlink (O_NOFOLLOW's ELOOP); never `absent`
#   not-regular   a FIFO, directory or device; never `absent`
#   exposed       with refuse_exposed: another account can change the file, or owns it
#   oversize      larger than `max`
#   unreadable    any other open or read failure, a short read included
#   invalid-utf8  read_text and read_json: the content is not valid UTF-8
#   invalid-json  read_json: not JSON
#   not-container read_json: valid JSON whose top level is not an object or
#                 array (so a `null` file never reads as success with no data)
#
# is_content_fault($why) is true for the last three: the file was read, and
# what it holds is wrong. A caller reports those as content, the rest as access.
#
# A gate branches on these, so a symlinked or device config never reads as
# "not configured".
#
#   O_NOFOLLOW   the kernel refuses a symlink atomically: no lstat-then-open
#                pair for a same-uid process to swap a file into.
#   O_NONBLOCK   a FIFO planted at the path cannot hang the caller on open.
#   -f on the open handle, so a FIFO, directory or device is refused without a
#                second lookup.
#   fstat length taken BEFORE the read, so a short read cannot shorten its own
#                expectation and pass. A LONGER read is not an error: some
#                records are appended to while they are read.
#
# %o: max => N refuses a larger file; head => N reads at most the first N
# octets of any size of file; follow => 1 reads through a symlink;
# refuse_exposed => 1 refuses a file that is_exposed.

sub is_content_fault {
    my ($why) = @_;
    return defined $why && $why =~ /\A(?:invalid-utf8|invalid-json|not-container)\z/ ? 1 : 0;
}

# is_not_object($data, $why) — true when read_json read well-formed JSON whose
# top level is not an object: an array (data, but not a hash) or a null or bare
# scalar (`not-container`). A caller that needs an object reports this as the
# wrong shape, never as a syntax error.
sub is_not_object {
    my ($data, $why) = @_;
    return 0 if ref $data eq 'HASH';
    return defined $data || (defined $why && $why eq 'not-container') ? 1 : 0;
}

# is_exposed(\@stat) — true when an account other than the one running can write
# to the file: it belongs to another, or its mode lets the group or others write.
sub is_exposed {
    my ($st) = @_;
    return $st->[4] != $> || ($st->[2] & 022) ? 1 : 0;
}

# _open_ro($path, $follow, $refuse_exposed) -> ($fh, undef, \@stat) or (undef, $why, undef, $err):
# the open every read shares, so the reason vocabulary has one source.
sub _open_ro {
    my ($path, $follow, $refuse_exposed) = @_;
    require Fcntl;
    my $flags = Fcntl::O_RDONLY() | Fcntl::O_NONBLOCK();
    $flags |= Fcntl::O_NOFOLLOW() unless $follow;
    my $fh;
    unless (sysopen($fh, $path, $flags)) {
        my $err = "$!";
        return (undef, 'absent',      undef, $err) if $!{ENOENT};
        return (undef, 'symlink',     undef, $err) if $!{ELOOP};
        return (undef, 'not-regular', undef, $err) if $!{ENXIO};
        # What others can change is `exposed` even where this account cannot read it.
        if ($refuse_exposed && $!{EACCES}) {
            my @st = lstat $path;
            return (undef, 'exposed', undef, $err) if @st && -f _ && is_exposed(\@st);
        }
        return (undef, 'unreadable',  undef, $err);
    }
    my @st = stat $fh;
    unless (@st && -f _) {
        close $fh;
        return (undef, 'not-regular', undef, 'not a regular file');
    }
    if ($refuse_exposed && is_exposed(\@st)) {
        close $fh;
        return (undef, 'exposed', undef, 'another account can change it');
    }
    binmode($fh, ':raw');
    return ($fh, undef, \@st);
}

sub read_bytes {
    my ($path, %o) = @_;
    Carp::croak('read_bytes: list context required') unless wantarray;
    my ($fh, $why, $st, $err) = _open_ro($path, $o{follow}, $o{refuse_exposed});
    return (undef, $why, undef, $err) unless $fh;
    if (defined $o{max} && $st->[7] > $o{max}) {
        close $fh;
        return (undef, 'oversize', undef, "larger than $o{max} octets");
    }
    my $want = $st->[7];
    my $octets;
    if (defined $o{head}) {
        $want = $o{head} if $o{head} < $want;
        $octets = '';
        while (length($octets) < $want) {
            my $n = sysread($fh, $octets, $want - length($octets), length $octets);
            last unless $n;
        }
    } else {
        $octets = do { local $/; <$fh> };
    }
    close $fh;
    $octets = '' unless defined $octets;
    return (undef, 'unreadable', undef,
            'short read (' . length($octets) . " of $want octets)")
        if length($octets) < $want;
    return ($octets, undef, $st);
}

# each_line($path, $cb) — streams a file a line at a time, as bytes with
# their line ends, for files too large to hold whole (transcripts); the caller
# decodes each line, so it can count a bad one rather than stop. $cb returning
# false stops the read early. Returns (1, undef, \@stat) or (undef, $why, undef,
# $detail) as the other reads. A read that ends short of the size fstat gave at
# open is `unreadable`, as in read_bytes: readline ends the same way on an I/O
# error as at end of file.
sub each_line {
    my ($path, $cb) = @_;
    Carp::croak('each_line: list context required') unless wantarray;
    my ($fh, $why, $st, $err) = _open_ro($path);
    return (undef, $why, undef, $err) unless $fh;
    my ($seen, $stopped) = (0, 0);
    while (defined(my $line = <$fh>)) {
        $seen += length $line;
        unless ($cb->($line)) { $stopped = 1; last }
    }
    close $fh;
    return (undef, 'unreadable', undef, "short read ($seen of $st->[7] octets)")
        if !$stopped && $seen < $st->[7];
    return (1, undef, $st);
}

sub read_text {
    my ($path, %o) = @_;
    Carp::croak('read_text: list context required') unless wantarray;
    my ($bytes, $why, $st, $detail) = read_bytes($path, %o);
    return (undef, $why, undef, $detail) unless defined $bytes;
    my $chars = eval { decode_text($bytes, $path) };
    return (undef, 'invalid-utf8', undef, 'not valid UTF-8') unless defined $chars;
    return ($chars, undef, $st);
}

sub read_json {
    my ($path, %o) = @_;
    Carp::croak('read_json: list context required') unless wantarray;
    my ($chars, $why, $st, $detail) = read_text($path, %o);
    return (undef, $why, undef, $detail) unless defined $chars;
    (my $data, $why, $detail) = decode_json_text($chars);
    return defined $data ? ($data, undef, $st) : (undef, $why, undef, $detail);
}

# decode_json_text($chars): read_json's decoding half, for a caller that already
# holds the text. ($data), or (undef, $why, $detail) with read_json's reasons.
sub decode_json_text {
    my ($chars) = @_;
    Carp::croak('decode_json_text: list context required') unless wantarray;
    require JSON::PP;
    my $data;
    unless (eval { $data = JSON::PP->new->decode($chars); 1 }) {
        # JSON::PP's own message, without its " at <file> line <n>." tail.
        (my $err = $@ || 'not JSON') =~ s/,? at \S+ line \d+\.?\s*\z//;
        $err =~ s/\s+\z//;
        return (undef, 'invalid-json', $err);
    }
    return (undef, 'not-container', 'top level is not an object or array')
        unless ref $data eq 'HASH' || ref $data eq 'ARRAY';
    return ($data);
}

# is_json_bool($v) — a JSON boolean, or 0/1 from a round-trip: the one test the
# config readers share for a decoded boolean.
sub is_json_bool {
    my ($v) = @_;
    return ref($v) eq 'JSON::PP::Boolean' || (defined $v && !ref($v) && $v =~ /\A[01]\z/);
}

# is_str($v) — a decoded JSON string, not a number: JSON::PP gives a number an SV
# with no string flag, so a key retyped from string to number is caught here
# rather than read as a string. Same test JSON::PP applies when it encodes.
sub is_str {
    my ($v) = @_;
    return 0 unless defined $v && !ref $v;
    require B;
    return (B::svref_2object(\$v)->FLAGS & B::SVp_POK()) ? 1 : 0;
}

# is_answered($result) — a question tool's result the owner answered: a hash
# whose `answers` is a non-empty hash, with no `afkTimeoutMs` (a timed-out
# question carries that key and no answers). The one statement of "answered",
# used by the question-stop hook.
sub is_answered {
    my ($r) = @_;
    return 0 unless ref $r eq 'HASH' && ref $r->{answers} eq 'HASH';
    return 0 if exists $r->{afkTimeoutMs} || !%{ $r->{answers} };
    return 1;
}

# read_context_block($path) — the `# changeset-context:` block at the head of a
# changeset artefact, as its `#` lines: the one reader for the parties that bind
# to it (CWF::ReportPreserve's over-cap fact, cwf-record-code-review-disposition's
# breach window, security-review-classify's `changeset-context:` state, and
# CWF::Common::context_records_of). Each keeps its own grammar; this owns the
# open and the bounds.
#
# THE HEADER IS WHAT MAKES A FILE AN ARTEFACT, and the terminator what makes it
# whole: without the first, any comment-headed file is parsed as a changeset;
# without the second, a truncated one parses as complete and a missing record
# reads as a genuine absence. `\A\#`, not `\A\# `: the block carries a bare `#`
# line. Only the block is read: the rest of the file is a diff under review, and
# a `#` line in it is content, never a record. Bounded at CONTEXT_MAX_LINES.
#
# Returns (\@lines, undef, $ended, $task): the lines between header and
# terminator without line ends; $ended 0 when the scan stopped first (truncated
# or malformed); $task the task path the header names. Or (undef, $why), $why in
# {absent, symlink, not-regular, unreadable, not-artefact, oversize}. Slot 2 is
# the "block ended" flag, not a stat.
#
# A constant, so the one writer, security-review-changeset, refuses a block at
# the same bound every reader enforces (Task 322) and no caller can move it: a
# block the writer emits past it voids the round's record.
use constant CONTEXT_MAX_LINES => 256;

sub read_context_block {
    my ($path) = @_;
    Carp::croak('read_context_block: list context required') unless wantarray;
    my ($fh, $why) = _open_ro($path);
    return (undef, $why) unless $fh;
    my $first = <$fh>;
    my ($task) = defined $first ? $first =~ /\A\# changeset-context: v\d+ (.+?)\r?\n?\z/a : ();
    unless (defined $task) {
        close $fh;
        return (undef, 'not-artefact');
    }
    my ($ended, @lines);
    while (my $line = <$fh>) {
        $line =~ s/\r?\n\z//;
        if ($line eq '# changeset-context: end') { $ended = 1; last }
        last unless $line =~ /\A\#/;
        if (@lines >= CONTEXT_MAX_LINES) { close $fh; return (undef, 'oversize') }
        push @lines, $line;
    }
    close $fh;
    return (\@lines, undef, $ended ? 1 : 0, $task);
}

# read_stdin_bytes() -> everything on STDIN, as bytes ('' at once-EOF).
sub read_stdin_bytes {
    binmode STDIN, ':raw';
    my $bytes = do { local $/; <STDIN> };
    return defined $bytes ? $bytes : '';
}

# read_stdin_line() -> one line from STDIN, decoded, without its line end;
# undef at EOF. An answer that is not valid UTF-8 comes back as U+FFFD, which
# no prompt accepts as a choice (and which is not the empty answer a prompt may
# take as its default), so an interactive prompt repeats rather than aborts.
sub read_stdin_line { return _read_line(\*STDIN, 'STDIN') }

sub _read_line {
    my ($fh, $name) = @_;
    binmode $fh, ':raw';
    my $line = <$fh>;
    return unless defined $line;
    $line =~ s/\r?\n\z//;
    my $chars = eval { decode_text($line, $name) };
    return defined $chars ? $chars : "\x{FFFD}";
}

# read_tty_line($prompt) -> ($line, undef, undef, undef), or
# (undef, $why, undef, $detail) with $why `no-terminal`, `write-failed` or
# `eof`. The prompt and the answer go through the controlling terminal, so a
# piped stdout neither hides the prompt nor logs the expected answer. The
# file reads' shape, because it returns a reason; the caller owns the prose.
sub read_tty_line {
    my ($prompt) = @_;
    Carp::croak('read_tty_line: list context required') unless wantarray;
    open(my $tty, '+<', '/dev/tty') or return (undef, 'no-terminal', undef, "$!");
    binmode $tty, ':raw';
    my $ok = print {$tty} encode_text($prompt, 'the prompt');
    my $flushed = $ok && $tty->flush;
    unless ($flushed) {
        my $err = "$!";
        close $tty;
        return (undef, 'write-failed', undef, $err);
    }
    my $line = _read_line($tty, 'the terminal');
    close $tty;
    return defined $line ? ($line, undef, undef, undef) : (undef, 'eof', undef, undef);
}

# confirm_typed($prompt, $want) -> () when the owner typed exactly $want at the
# controlling terminal, else ($why, $phrase): $why is 'mismatch' (an answer that
# was not $want) or 'terminal' (no answer could be read), and $phrase says so for
# a person. Callers branch on $why, never on the phrase. Each adds its own
# remedy and its own checks before it (a stdin test, a name allowlist). This is
# friction, not a control: a session can make a terminal of its own.
sub confirm_typed {
    my ($prompt, $want) = @_;
    my ($answer, $tty_why) = read_tty_line($prompt);
    my %no = ('no-terminal'  => 'there is no controlling terminal',
              'write-failed' => 'the prompt could not be written to the terminal',
              eof            => 'no answer (end of input)');
    # An unknown reason refuses too: a failure is never read as a yes.
    return ('terminal', $no{$tty_why} // "the terminal could not be read ($tty_why)")
        if defined $tty_why;
    return () if $answer eq $want;
    return ('mismatch', 'the confirmation did not match');
}

# --- Writes -----------------------------------------------------------------

# _resolve_mode($path, $requested) -> a numeric mode, or croaks.
#
# The single place a caller's permission intent is turned into the mode the new
# inode will carry. Every branch that can croak is a CALLER fault, which is why
# they croak rather than die: the useful line number is the call site's.
#
# `'preserve'` is the destination's own mode, unmodified apart from the 07000
# strip. It deliberately does NOT narrow: a wide mode on a host-owned file is
# the host's choice. The setuid/setgid/sticky strip applies to both branches:
# carrying those bits onto a NEW inode CwF creates is CwF's act, not the host's.
#
# The symlink and non-regular refusals belong to `'preserve'` ALONE. Numeric
# callers keep replace-the-destination semantics, which the run marker and
# plan-mechanical-check rely on: the same-directory temp plus rename REPLACES a
# pre-planted symlink rather than following it. Under `'preserve'` the refusal
# is required instead, because lstat reports 0777 on a symlink and "preserving"
# that would publish a world-writable file.
sub _resolve_mode {
    my ($path, $requested) = @_;

    Carp::croak("write_bytes: mode must be a numeric mode or 'preserve', not undef")
        unless defined $requested;
    Carp::croak("write_bytes: mode must be a numeric mode or 'preserve', not a "
        . ref($requested) . " reference")
        if ref $requested;

    if ($requested !~ /\A[0-9]+\z/) {
        Carp::croak("write_bytes: mode must be a numeric mode or 'preserve', "
            . "not '$requested'")
            unless $requested eq 'preserve';

        # ENOENT is "nothing to preserve"; every other lstat failure means the
        # destination may well exist and we could not look at it. Falling back
        # to 0600 there would NARROW a file this branch exists to leave alone.
        my @st = lstat $path;
        if (!@st) {
            Carp::croak("write_bytes: cannot lstat " . display($path) . ": $!") unless $!{ENOENT};
            return 0600;   # absent destination: nothing to preserve
        }
        Carp::croak("write_bytes: refusing to preserve the mode of a symlink: " . display($path))
            if -l _;
        Carp::croak("write_bytes: mode => 'preserve' needs a regular file at " . display($path))
            unless -f _;
        return $st[2] & 07777 & ~07000;
    }

    # A LEADING-ZERO string: '0600' numifies to DECIMAL 600, so it does not
    # round-trip and is refused rather than silently read in the wrong base.
    Carp::croak("write_bytes: mode must be a numeric mode or 'preserve', "
        . "not the string '$requested' (a leading zero is not an octal literal here)")
        if $requested ne $requested + 0;

    Carp::croak(sprintf("write_bytes: mode 0%o has bits outside 07777", $requested))
        if $requested & ~07777;
    Carp::croak(sprintf("write_bytes: mode 0%o sets setuid/setgid/sticky", $requested))
        if $requested & 07000;

    return $requested;
}

# write_bytes($path, $bytes, mode => N|'preserve') -> 1, or dies.
#
# Same-directory temp file, fchmod on the handle, checked close, rename. mode is
# REQUIRED: a numeric mode (07777 at most, none of setuid/setgid/sticky) or
# 'preserve', the destination's own mode (0600 when absent); never the umask.
# Content with a code point above 0xFF is refused: it is characters, not bytes.
# Caller faults croak (the call site's line); environment faults die.
sub write_bytes {
    my ($path, $bytes, %opts) = @_;
    Carp::croak('write_bytes: no content') unless defined $bytes;
    utf8::downgrade(my $octets = $bytes, 1)
        or Carp::croak('write_bytes: content for ' . display($path) . ' is not bytes; encode it first');
    # `exists`, not truth: mode => 0 is a legal request.
    Carp::croak("write_bytes: 'mode' is required (a numeric mode, or 'preserve')")
        unless exists $opts{mode};
    my $mode = _resolve_mode($path, $opts{mode});
    my $shown = display($path);
    require File::Basename;
    require File::Temp;

    my $dir = File::Basename::dirname($path);
    unless (-d $dir) {
        require File::Path;
        # 0700 (Task 318, FR14 item 6): a level created here is private whatever
        # the umask. make_path's error option, so a failure names its own errno.
        File::Path::make_path($dir, { mode => 0700, error => \my $mkerr });
        die "[CWF] ERROR: cannot mkdir " . display($dir) . ": "
          . join('; ', map { values %$_ } @$mkerr) . "\n"
            if @$mkerr || !-d $dir;
    }

    my $base = File::Basename::basename($path);
    my $tmp  = File::Temp->new(DIR => $dir, TEMPLATE => ".${base}.XXXXXX", UNLINK => 0);
    binmode($tmp, ':raw');
    print {$tmp} $octets
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot write a temp file for $shown: $e\n" };

    # ON THE HANDLE (fchmod), before close, never by name: the temp name sits in
    # a directory another same-uid process may write, and a name swapped for a
    # symlink would carry a by-path chmod to any file that uid owns.
    chmod $mode, $tmp
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot chmod a temp file for $shown: $e\n" };
    # close is part of the write: a flush failure (disk full) surfaces here.
    close $tmp
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot close a temp file for $shown: $e\n" };
    rename "$tmp", $path
        or do { my $e = $!; unlink "$tmp"; die "[CWF] ERROR: cannot rename a temp file to $shown: $e\n" };
    return 1;
}

# write_text($path, $chars, mode =>) -> 1, or dies (an unencodable string names
# the path).
sub write_text {
    my ($path, $chars, %opts) = @_;
    Carp::croak('write_text: no content') unless defined $chars;
    return write_bytes($path, encode_text($chars, $path), %opts);
}

# write_json($path, $data, mode =>) -> 1, or dies. Pretty, canonical, UTF-8.
sub write_json {
    my ($path, $data, %opts) = @_;
    require JSON::PP;
    my $text = JSON::PP->new->pretty->indent_length(2)->canonical->encode($data);
    return write_text($path, $text, %opts);
}

# append_text($path, $chars, create => 0|1) -> (1) or (0, $why).
#
# One line (a trailing newline is added if absent): O_APPEND, O_NOFOLLOW,
# O_NONBLOCK, 0600 on create, -f on the handle, one write, checked close. Never
# dies and never warns: its callers include hooks and diagnostics that must not.
# $why is absent, not-regular, or unwritable with the cause appended.
sub append_text {
    my ($file, $line, %opt) = @_;
    return (0, 'unwritable (no path)') unless defined $file && length $file;
    return (0, 'unwritable (no line)') unless defined $line && !ref $line;
    require Fcntl;
    chomp(my $text = $line);
    # One call, one line (Task 318, FR14 item 5): a control or line-separator
    # character would let a value forge a second line to a reader (an agent, a
    # terminal), so each is written as its escape. The escapes are JSON's, so a
    # JSON line stays parseable.
    my %named = ("\r" => '\r', "\n" => '\n', "\t" => '\t');
    $text =~ s{($LINE_BREAKING)}{$named{$1} // sprintf('\u%04X', ord $1)}ge;
    my $octets = eval { encode_text("$text\n", $file) };
    return (0, 'unwritable (not encodable)') unless defined $octets;
    my $flags = Fcntl::O_WRONLY() | Fcntl::O_APPEND() | Fcntl::O_NOFOLLOW()
              | Fcntl::O_NONBLOCK();
    $flags |= Fcntl::O_CREAT() if $opt{create};
    # ENXIO is a FIFO with no reader: not a regular file, like the -f refusal.
    sysopen(my $fh, $file, $flags, 0600)
        or return (0, $!{ENOENT} ? 'absent' : $!{ENXIO} ? 'not-regular' : "unwritable ($!)");
    unless (-f $fh) { close $fh; return (0, 'not-regular') }
    binmode($fh, ':raw');
    # One print => one write() => atomic append for a line this short (O_APPEND).
    my $ok = print { $fh } $octets;
    my $err = $ok ? undef : "$!";
    # close is part of the write: a flush failure surfaces here and nowhere else.
    unless (close $fh) { $ok = 0; $err //= "$!" }
    return $ok ? (1) : (0, "unwritable ($err)");
}

# --- Locks ------------------------------------------------------------------

# Seconds between non-blocking lock attempts; a test sets it sub-second.
our $FLOCK_POLL = 0.05;
my %FLOCK_HELD;

# with_flock($path, 'sh'|'ex', $bound|undef, \&code) -> ('locked') | ('timeout')
#   | ('unlockable', $why)
#
# Runs code holding flock on $path, created 0600 when absent. $bound is the wait
# in seconds; undef blocks without limit. code runs in void context: a caller
# wanting its result captures it in the closure, so the lock outcome can never
# be confused with the code's own return. $why is symlink, not-regular,
# open-failed: <errno> or lock-failed: <errno>.
#
# NOT re-entrant: a nested call on a path this process holds dies, whatever the
# mode, because an 'ex' request under a 'sh' hold would deadlock against itself
# (flock converts, it does not nest). The held entry is cleared on every exit,
# code dying included.
sub with_flock {
    my ($path, $mode, $bound, $code) = @_;
    Carp::croak("with_flock: mode must be 'sh' or 'ex'")
        unless defined $mode && ($mode eq 'sh' || $mode eq 'ex');
    Carp::croak('with_flock: code is not a CODE ref') unless ref $code eq 'CODE';
    Carp::croak('with_flock: nested call on ' . display($path)) if $FLOCK_HELD{$path};
    require Fcntl;
    require Time::HiRes;

    my $flags = Fcntl::O_RDWR() | Fcntl::O_CREAT() | Fcntl::O_NOFOLLOW() | Fcntl::O_NONBLOCK();
    sysopen(my $fh, $path, $flags, 0600)
        or return ('unlockable', $!{ELOOP} ? 'symlink'
                               : ($!{EISDIR} || $!{ENXIO}) ? 'not-regular'
                               : "open-failed: $!");
    unless (-f $fh) { close $fh; return ('unlockable', 'not-regular') }

    my $op = $mode eq 'sh' ? Fcntl::LOCK_SH() : Fcntl::LOCK_EX();
    if (defined $bound) {
        my $deadline = Time::HiRes::time() + $bound;
        until (flock($fh, $op | Fcntl::LOCK_NB())) {
            # Only "held by another" is worth waiting out; any other error is
            # reported as itself, not as a busy lock.
            unless ($!{EWOULDBLOCK} || $!{EAGAIN}) {
                my $e = "$!";
                close $fh;
                return ('unlockable', "lock-failed: $e");
            }
            my $left = $deadline - Time::HiRes::time();
            if ($left <= 0) { close $fh; return ('timeout') }
            Time::HiRes::sleep($left < $FLOCK_POLL ? $left : $FLOCK_POLL);
        }
    } else {
        flock($fh, $op) or do { my $e = "$!"; close $fh; return ('unlockable', "lock-failed: $e") };
    }

    local $FLOCK_HELD{$path} = 1;
    $code->();
    close $fh;
    return ('locked');
}

# --- Processes --------------------------------------------------------------

# Environment names removed from EVERY child. The scrub is unconditional: a flag
# list is per-invocation and this is not, so an opt-in would be a standing
# control a call site loses by omission with nothing detecting the omission.
# GIT_EXTERNAL_DIFF makes git run an arbitrary program on a diff, and
# GIT_CONFIG_COUNT / GIT_CONFIG_KEY_<n> / GIT_CONFIG_PARAMETERS inject arbitrary
# config into any invocation (`GIT_CONFIG_PARAMETERS="'diff.external=…'"` makes
# the driver's stdout BECOME the diff; measured, Task 272). The set is
# ENUMERATED, never a GIT_* glob: a glob would also drop GIT_DIR, GIT_WORK_TREE
# and GIT_INDEX_FILE, changing which repository the child operates on.
#
# NOT here, and deferred rather than forgotten (BACKLOG): GIT_SSH,
# GIT_SSH_COMMAND, GIT_PROXY_COMMAND, GIT_ASKPASS and
# GIT_ALTERNATE_OBJECT_DIRECTORIES. Scrubbing those changes how a user's
# configured transport authenticates, which deserves its own reasoning.
my @GIT_ENV_SCRUB = qw(
    GIT_EXTERNAL_DIFF GIT_PAGER
    GIT_CONFIG_COUNT GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM GIT_CONFIG
    GIT_CONFIG_PARAMETERS
    GIT_ATTR_NOSYSTEM
);

my %CAPTURE_OPTS   = map { $_ => 1 } qw(chdir env stderr unset stdin timeout);
my %CAPTURE_STDERR = map { $_ => 1 } qw(inherit discard merge capture);

# The child's setup, shared by capture_cmd, run_quiet and call_in_child: the environment scrub
# and the caller's env, then chdir. Runs in the child only; every failure is
# POSIX::_exit(127), never die (a die would run inherited END blocks, Task 159).
sub _child_env {
    my ($opt) = @_;
    if (defined $opt->{chdir}) {
        chdir $opt->{chdir} or POSIX::_exit(127);
    }
    delete $ENV{$_} for @GIT_ENV_SCRUB;
    delete $ENV{$_} for grep { /\AGIT_CONFIG_(?:KEY|VALUE)_[0-9]+\z/ } keys %ENV;
    delete $ENV{$_} for @{ $opt->{unset} || [] };
    # `keys`, not `each`: `each` uses the hash's own iterator, which the caller
    # may have been part-way through.
    my $env = $opt->{env} || {};
    $ENV{$_} = $env->{$_} for keys %$env;
    return;
}

# capture_cmd(\%opt, $program, @args) — run $program with no shell and capture
# its stdout as bytes. $program is exec'd through $PATH unless it holds a slash.
#
# List form so a derived argument reaches execvp as ONE argument whatever bytes
# it holds. THAT CLOSES SHELL INJECTION, NOT OPTION INJECTION: a value beginning
# with `-` is still read as a flag by the program, so a caller- or
# config-supplied argument needs `--` exactly as it would have without this.
#
# %opt (\%opt is first and MANDATORY; {} is the common call):
#   chdir  => <path>        run the child there (default: inherit)
#   env    => \%vars        set in the child AFTER the scrub
#   unset  => \@names       removed in the child on top of the scrub
#   stderr => 'inherit'|'discard'|'merge'|'capture'   default 'inherit';
#                           'capture' returns it, as bytes, as a fourth value
#                           (through an unnamed temporary file, so a large
#                           stderr cannot block the child)
#   stdin  => $bytes        fed to the child's STDIN (default /dev/null). All of
#                           it is written before any output is read, which is
#                           safe for a child that reads all its input first.
#                           SIGPIPE is ignored for the write, and EPIPE means
#                           only that the child did not read its input: the
#                           exit status says whether it failed.
#   timeout => <seconds>    a positive whole number: the child runs in its own
#                           process group, and when it has not finished by then
#                           the whole group is killed (Task 317). The result is
#                           -2 with $detail 'timeout', so a hang never reads as
#                           a clean, empty run. An alarm the caller set is kept
#                           (the sooner applies; the rest is re-armed), and
#                           INT/TERM kill the group, then the caller.
#   any other key           croak (a caller error)
#
# Returns ($stdout, $code, $detail):
#   $stdout  raw bytes, never decoded, never undef; POSSIBLY PARTIAL on -2 and
#            on a non-zero exit.
#   $code    >= 0 the exit status; -1 fork failed; -2 the child did not exit
#            normally (a signal or the timeout), or the pipe could not be closed
#   $detail  undef on success; $! on -1; the signal number on a signalled child;
#            'timeout' when the time limit killed it
#   $stderr  under stderr => 'capture' only: the child's stderr as raw bytes
# In SCALAR context returns $stdout, and DIES on a spawn failure or a signalled
# child, which would otherwise read as "no output" or a complete one.
#
# THE STATUS IS DECODED, NOT SHIFTED: `$? >> 8` is 0 for a signal-killed child.
# The parent drains the pipe to EOF before close, so a large capture cannot
# deadlock against a child blocked on a full pipe. A failed exec or chdir
# reports 127, indistinguishable from the program's own 127.
sub capture_cmd {
    my ($opt, $program, @args) = @_;
    $opt = {} unless defined $opt;
    for my $k (sort keys %$opt) {
        Carp::croak("capture_cmd: unrecognised option '$k'") unless $CAPTURE_OPTS{$k};
    }
    # Checked here, in the parent: a die in the child would run inherited END blocks.
    Carp::croak('capture_cmd: env must be a hash ref')
        if defined $opt->{env} && ref $opt->{env} ne 'HASH';
    Carp::croak('capture_cmd: unset must be an array ref')
        if defined $opt->{unset} && ref $opt->{unset} ne 'ARRAY';
    # `//`-style test, not `||`: `stderr => ''` is a caller error.
    my $stderr = defined $opt->{stderr} ? $opt->{stderr} : 'inherit';
    Carp::croak("capture_cmd: stderr must be 'inherit', 'discard', 'merge' or 'capture', "
                . "not '$stderr'")
        unless $CAPTURE_STDERR{$stderr};
    my $limit = $opt->{timeout};
    Carp::croak('capture_cmd: timeout must be a positive whole number of seconds')
        if defined $limit && $limit !~ /\A[1-9][0-9]*\z/;
    my $feed = $opt->{stdin};
    if (defined $feed) {
        utf8::downgrade(my $o = $feed, 1)
            or Carp::croak('capture_cmd: stdin is not bytes; encode it first');
        $feed = $o;
    }
    my $want = wantarray;
    Carp::croak("capture_cmd: stderr => 'capture' needs list context (it is the fourth value)")
        if $stderr eq 'capture' && !$want;
    require POSIX;   # before the fork: the child must not load anything

    my ($in_r, $in_w, $err_fh);
    if ($stderr eq 'capture') {
        open($err_fh, '+>', undef) or return _spawn_failed($want, "no temporary file: $!");
    }
    if (defined $feed) {
        pipe($in_r, $in_w) or return _spawn_failed($want, "$!");
    }
    my $pid = open(my $fh, '-|');
    unless (defined $pid) {
        my $err = "$!";
        close $in_r if $in_r;
        close $in_w if $in_w;
        return _spawn_failed($want, $err);
    }
    if ($pid == 0) {
        # Its own group, so the time limit kills whatever it started too.
        POSIX::setpgid(0, 0) or POSIX::_exit(127) if defined $limit;
        # Every redirect is CHECKED: each is a stated guarantee (the /dev/null
        # STDIN exists so a git child cannot consume the JSON a hook is fed).
        if (defined $feed) {
            close $in_w;
            open(STDIN, '<&', $in_r) or POSIX::_exit(127);
        } else {
            open(STDIN, '<', '/dev/null') or POSIX::_exit(127);
        }
        if ($stderr eq 'capture') {
            open(STDERR, '>&', $err_fh) or POSIX::_exit(127);
        } elsif ($stderr eq 'discard') {
            open(STDERR, '>', '/dev/null') or POSIX::_exit(127);
        } elsif ($stderr eq 'merge') {
            open(STDERR, '>&', \*STDOUT) or POSIX::_exit(127);
        }
        _child_env($opt);
        { no warnings 'exec'; exec { $program } $program, @args; }
        POSIX::_exit(127);
    }
    my $timed_out;
    # An alarm the caller already set (a hook's own deadline) is kept: the
    # sooner of the two applies, and the rest of the caller's is re-armed after.
    my ($outer, $t0) = (0, time);
    if (defined $limit) {
        # Set here too, so the group exists before the alarm can name it.
        POSIX::setpgid($pid, $pid);
        $outer = alarm 0;
        $limit = $outer if $outer && $outer < $limit;
    }
    my ($out, $closed, $status);
    {
        # Local to this block, which ends before the caller's alarm is re-armed,
        # so the caller's handler is back for it, and back on any unwind too.
        local $SIG{ALRM} = defined $limit ? sub { $timed_out = 1; kill 'KILL', -$pid } : $SIG{ALRM};
        # Its own group is out of a terminal Ctrl-C's reach, so pass the signal
        # on, then die of it as the caller would have.
        local @SIG{qw(INT TERM)} = defined $limit
            ? (map { my $s = $_; sub { kill 'KILL', -$pid; $SIG{$s} = 'DEFAULT'; kill $s, $$ } }
                   qw(INT TERM))
            : @SIG{qw(INT TERM)};
        alarm $limit if defined $limit;
        if (defined $feed) {
            close $in_r;
            binmode $in_w, ':raw';
            local $SIG{PIPE} = 'IGNORE';
            print {$in_w} $feed;   # EPIPE: the child did not read; its status decides
            close $in_w;
        }
        binmode $fh, ':raw';
        $out = do { local $/; <$fh> };
        $out = '' unless defined $out;
        $closed = close $fh;
        $status = $?;
        alarm 0 if defined $limit;
    }
    if (defined $limit && $outer) {
        my $left = $outer - (time - $t0);
        # Expired meanwhile: fire it at once, under the caller's own handler.
        alarm($left > 0 ? $left : 1);
    }
    my ($code, $detail) = $timed_out                  ? (-2, 'timeout')
                        : POSIX::WIFSIGNALED($status) ? (-2, POSIX::WTERMSIG($status))
                        : (!$closed && $status == -1)  ? (-2, undef)
                        : !POSIX::WIFEXITED($status)   ? (-2, undef)
                        :                                (POSIX::WEXITSTATUS($status), undef);
    unless ($want) {
        die "capture_cmd: " . display($program) . " did not exit normally"
          . (defined $detail ? " (signal $detail)" : '') . "\n"
            if $code == -2;
        return $out;
    }
    if ($err_fh) {
        seek $err_fh, 0, 0;
        binmode $err_fh, ':raw';
        my $err = do { local $/; <$err_fh> };
        close $err_fh;
        return ($out, $code, $detail, defined $err ? $err : '');
    }
    return ($out, $code, $detail);
}

sub _spawn_failed {
    my ($want, $err) = @_;
    die "capture_cmd: cannot start a child process: $err\n" unless $want;
    return ('', -1, $err);
}

# run_quiet(@cmd) — run a command with no shell and its stdin, stdout and
# stderr on /dev/null.
#
# Block-form exec, so a one-element command never reaches a shell, and
# capture_cmd's child setup (the environment scrub; checked redirects).
#
# Returns: scalar context — the exit code; -1 if fork failed; -2 for a child
# that did not exit normally (a signal), so a signal-killed child never reads
# as exit 0. List context — ($code, $raw_status), the same $code and the full
# $? so a caller can decode it itself.
sub run_quiet {
    my @cmd = @_;
    Carp::croak('run_quiet: no command') unless @cmd;
    require POSIX;   # before the fork: the child must not load anything
    my $pid = fork();
    return wantarray ? (-1, undef) : -1 unless defined $pid;
    if ($pid == 0) {
        open(STDIN,  '<', '/dev/null') or POSIX::_exit(127);
        open(STDOUT, '>', '/dev/null') or POSIX::_exit(127);
        open(STDERR, '>', '/dev/null') or POSIX::_exit(127);
        _child_env({});
        { no warnings 'exec'; exec { $cmd[0] } @cmd; }
        POSIX::_exit(127);
    }
    waitpid($pid, 0);
    my $status = $?;
    my $code = POSIX::WIFEXITED($status) ? POSIX::WEXITSTATUS($status) : -2;
    return wantarray ? ($code, $status) : $code;
}

# call_in_child($code, $seconds) — run Perl code in a child process, for at most
# $seconds (a fraction is allowed), and return the bytes it returns.
#
# For code that cannot be trusted to finish: Perl holds a signal back until the
# regex or the compile in progress ends, so an alarm in the same process may never
# act. Killing another process always does.
#
# Returns ($bytes), or (undef, $why):
#   not-started   the pipe or the fork failed: nothing ran
#   timeout       the time was up
#   no-answer     it ended without an answer: it died, exited, was killed, or
#                 returned something that is not bytes
#
# The child's STDIN, STDOUT and STDERR are /dev/null, so a program that the code
# leaves behind cannot hold the caller's output open. When this returns, the child
# and whatever is still in its process group have been killed; a program that
# moved itself to another group has not.
sub call_in_child {
    my ($code, $seconds) = @_;
    Carp::croak('call_in_child: list context required') unless wantarray;
    require POSIX;         # before the fork: the child must not load anything
    require Time::HiRes;
    pipe(my $r, my $w) or return (undef, 'not-started');
    binmode $_, ':raw' for $r, $w;
    STDOUT->flush;         # or the child would hold a copy of what is unwritten
    STDERR->flush;
    my $deadline = Time::HiRes::time() + $seconds;
    my $pid = fork;
    return (undef, 'not-started') unless defined $pid;
    if ($pid == 0) {
        my $child = $$;
        close $r;
        POSIX::setpgid(0, 0) or POSIX::_exit(127);
        # For a caller that is itself killed. Later than the caller's own limit, so
        # that a timeout is never reported as `no-answer`.
        $SIG{ALRM} = 'DEFAULT';
        Time::HiRes::alarm($seconds + 0.5);
        open(STDIN,  '<', '/dev/null') or POSIX::_exit(127);
        open(STDOUT, '>', '/dev/null') or POSIX::_exit(127);
        open(STDERR, '>', '/dev/null') or POSIX::_exit(127);
        _child_env({});
        my $answer = eval { $code->() };
        # A copy that the code itself forked must not answer too.
        POSIX::_exit(127) unless $$ == $child && defined $answer && utf8::downgrade($answer, 1);
        # The length comes first: such a copy can also hold the pipe open, so end of
        # file is no sign of a whole answer, nor of one that was cut off.
        my $out = pack('N', length $answer) . $answer;
        while (length $out) {
            my $n = syswrite($w, $out);
            next if !defined $n && $!{EINTR};
            POSIX::_exit(127) unless $n;
            substr($out, 0, $n, '');
        }
        POSIX::_exit(0);
    }
    close $w;                      # while it is open here, end of file never comes
    POSIX::setpgid($pid, $pid);    # here too, so the group exists before it is killed
    my ($in, $why, $want) = ('');
    while (!defined $want || length($in) < $want) {
        my $left = $deadline - Time::HiRes::time();
        if ($left <= 0) { $why = 'timeout'; last }
        vec(my $ready = '', fileno($r), 1) = 1;
        next unless select($ready, undef, undef, $left) > 0;    # interrupted, or time is up
        my $n = sysread($r, $in, 65536, length $in);
        next if !defined $n && $!{EINTR};
        if (!$n) { $why = 'no-answer'; last }
        $want = 4 + unpack('N', $in) if !defined $want && length $in >= 4;
    }
    # Always, and before the wait, which keeps the number from being reused. The child
    # by its own number as well, in case the code moved it out of the group.
    kill 'KILL', -$pid, $pid;
    { local $?; waitpid $pid, 0 }
    return defined $why ? (undef, $why) : (substr($in, 4, $want - 4));
}

# --- Usage text -------------------------------------------------------------

# pod_usage(%args) — pod2usage, with the text encoded once and correctly.
#
# Renders the POD into memory, asking Pod::Text for UTF-8 output (its `utf8`
# option, present from the 2.x line), decodes it once, and prints it to the
# handle the call names (-output) or the one pod2usage would choose (STDOUT
# for an exit value below 2, else STDERR), through that handle's own layer.
# Always in-process (-noperldoc), so -verbose => 2 never starts perldoc. Then
# exits as pod2usage does (-exitval, 'NOEXIT' to return).
sub pod_usage {
    my (%args) = @_;
    require Pod::Usage;
    my $exit = exists $args{-exitval} ? $args{-exitval} : 2;
    my $out  = delete $args{-output};
    my $noexit = lc($exit) eq 'noexit';
    $out = ($noexit || $exit < 2) ? \*STDOUT : \*STDERR unless defined $out;
    my $buf = '';
    open(my $mem, '>', \$buf) or die "pod_usage: cannot open a buffer: $!\n";
    Pod::Usage::pod2usage(%args, -output => $mem, -exitval => 'NOEXIT',
                          -noperldoc => 1, -utf8 => 1);
    close $mem;
    my $text = eval { decode_text($buf, 'usage text') };
    $text = display($buf) unless defined $text;
    print {$out} $text or die "pod_usage: cannot write the usage text: $!\n";
    exit($exit) unless $noexit;
    return;
}

1;
