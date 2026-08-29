package Corpus;

use strict;
use warnings;
use utf8;
use re '/xmsa';

use Carp qw(croak);
use Encode ();
use Exporter qw(import);
use JSON::PP;
use PerlIO::encoding ();
use POSIX qw(WIFEXITED WEXITSTATUS);

use CWF::ArtefactHelpers ();
use CWF::Common ();

our @EXPORT_OK = qw(
    tracked_files open_utf8 slurp_lines write_jsonl_atomic write_json_atomic
    unit_id stage_stamp run_capture json_encoder
);

=head1 NAME

Corpus - shared scaffolding for the task-258 corpus extractors

=head1 SYNOPSIS

    use FindBin;
    use lib "$FindBin::Bin/../../../.cwf/lib";
    use lib $FindBin::Bin;
    use Corpus qw(tracked_files slurp_lines write_jsonl_atomic unit_id stage_stamp);

    my $files = tracked_files(sub { $_[0] =~ /\.pm\z/ });
    my $lines = slurp_lines($files->[0]);
    write_jsonl_atomic("$dir/units.jsonl", \@records, $scratch);
    my $stamp = stage_stamp("$dir/units.jsonl");

=head1 DESCRIPTION

Corpus enumeration, UTF-8 I/O, checked atomic writes, unit identity and the stage-stamp
format, shared by C<extract-perl.pl> and C<extract-markdown.pl>. Nothing is exported by
default: both callers are one-off evidence scripts, and an implicit import into a script
that also defines its own C<tracked_files> would shadow silently. Failures C<croak>, so
the reported line is the extractor's call site rather than a line inside this module
that both callers share.

This is task-local evidence under C<implementation-guide/>, not a shipped CwF asset
(design D1), so it carries no C<$VERSION> and is not hash-tracked.

=head1 FUNCTIONS

=over 4

=item json_encoder()

The one JSON encoder configuration for this task: canonical key order (so a stage stamp
over the output is reproducible) and C<utf8> encoding to bytes (so callers write to a
C<:raw> handle and no layer double-encodes).

=item run_capture(@argv)

Spawn C<@argv> list-form with no shell and capture stdout. Returns C<($stdout, $exit)>.
Croaks on a failed exec or death by signal — neither is a status a caller can branch on.

=item tracked_files($match_sub)

Arrayref of repository-tracked paths for which C<< $match_sub->($path) >> is true.

=item open_utf8($path, $mode)

A filehandle with an C<:encoding(UTF-8)> layer, never C<:utf8>.

=item slurp_lines($path)

Arrayref of chomped lines.

=item write_jsonl_atomic($path, \@records, $guard_base)

Encode C<@records> one JSON object per line and write atomically. Returns the record
count.

=item write_json_atomic($path, $data, $guard_base)

The same, for a single JSON document.

=item unit_id($path, $line, $name)

A unit's stable identity, C<path:line:name>, used to join vectors back to source text
across the Perl/Python boundary. Must not depend on row order.

=item stage_stamp($path)

sha256 hex over the file's raw bytes.

=back

=cut

sub json_encoder {
    return JSON::PP->new->canonical(1)->utf8(1)->allow_nonref(0);
}

# List-form spawn with no shell, capturing stdout through a pipe.
#
# `open '-|', LIST` is this repository's settled idiom for the job (capture_git in
# security-review-changeset and alignment-resolve, capture_git_z in
# plan-mechanical-check, CWF::Validate::SectionRefs::_scoped_files). An earlier
# revision here forked, redirected to a File::Temp and read the file back, which is
# twice the code for the same result and a temp file the pipe does not need.
#
# The plan-wide rule holds at every call site: `--` precedes path arguments, and exit
# status is decoded with WIFEXITED/WEXITSTATUS so that death by signal is distinct from
# a non-zero normal exit. `$!` is not meaningful after a child failure and is not
# reported.
sub run_capture {
    my (@argv) = @_;
    croak 'run_capture: empty argv' unless @argv;

    my $pid = open my $fh, '-|', @argv;
    croak "run_capture: cannot spawn $argv[0]: $!" unless defined $pid;
    binmode $fh, ':raw' or croak "run_capture: binmode: $!";

    local $/;
    my $out = <$fh>;
    $out = '' unless defined $out;

    # A close on a pipe fails when the child exits non-zero; that is expected here and
    # the status is read from $? rather than treated as an error.
    close $fh;
    my $status = $?;
    croak "run_capture: $argv[0] died by signal " . ($status & 127)
        unless WIFEXITED($status);
    return ($out, WEXITSTATUS($status));
}

# Tracked files only. An untracked file is not part of the repository under review, and
# including one would put unreviewed content into a committed artefact.
#
# The rule binds THIS function. Both extractors also accept an explicit --file list for
# fixtures, which does not pass through here; that path is operator-supplied and is
# documented as such at its own call site rather than claimed as an invariant of the
# whole corpus.
#
# -z plus a split on \0 because a tracked path may contain a newline
# (docs/conventions/git-path-output.md).
sub tracked_files {
    my ($match) = @_;
    croak 'tracked_files: $match must be a code ref' unless ref $match eq 'CODE';

    my ($out, $code) = run_capture('git', 'ls-files', '-z');
    croak "tracked_files: git ls-files exited $code" if $code != 0;

    my @paths = grep { length } split /\0/, $out;
    return [grep { $match->($_) } @paths];
}

# Every text handle is :encoding(UTF-8), never :utf8. The former validates and rejects
# malformed input; the latter is a no-check assertion that lets invalid bytes through to
# become a corrupt JSON string three stages downstream. Whether that layer croaks or
# substitutes is governed by $PerlIO::encoding::fallback, so it is pinned here rather
# than left to an unstated default.
sub open_utf8 {
    my ($path, $mode) = @_;
    $mode = '<' unless defined $mode;
    local $PerlIO::encoding::fallback = Encode::FB_CROAK();
    open my $fh, "$mode:encoding(UTF-8)", $path
        or croak "open_utf8: cannot open $path ($mode): $!";
    return $fh;
}

# Read a file into an arrayref of chomped lines.
sub slurp_lines {
    my ($path) = @_;
    my $fh = open_utf8($path, '<');
    my @lines;
    while (my $line = <$fh>) {
        chomp $line;
        push @lines, $line;
    }
    close $fh or croak "slurp_lines: close $path: $!";
    return \@lines;
}

# Containment guard shared by both writers. The scratch dir is the one boundary; the
# committed report.md is written by report.py, not through here.
sub _guard {
    my ($path, $guard_base) = @_;
    return unless defined $guard_base;
    my ($dir) = $path =~ m{\A (.*) / [^/]+ \z};
    $dir = '.' unless defined $dir && length $dir;
    CWF::Common::path_contained($dir, $guard_base)
        or croak "write: $path is outside $guard_base";
    return;
}

# Both writers delegate to CWF::ArtefactHelpers::atomic_write_text.
#
# An earlier revision hand-rolled same-directory tempfile -> checked print -> checked
# close -> rename, which is the shared helper's contract line for line. The comment
# justifying it cited the unchecked-close hazard — but that check is exactly what the
# shared helper already performs, so the stated reason for a new copy did not hold. The
# repository has litigated this: BACKLOG.md's "Converge the three symlink-safe atomic
# settings-writers" records the one accepted reason to hand-roll (an O_EXCL symlink
# reject that atomic_write_text does not provide), and this code needs no such defence.
# The pipeline's own report.md ranks atomic_write_text as a duplication cluster; adding
# a fourth instance inside the deliverable that measures it would have been absurd.
sub write_jsonl_atomic {
    my ($path, $records, $guard_base) = @_;
    croak 'write_jsonl_atomic: records must be an array ref' unless ref $records eq 'ARRAY';
    _guard($path, $guard_base);

    my $json = json_encoder();
    my $blob = join '', map { $json->encode($_) . "\n" } @{$records};
    CWF::ArtefactHelpers::atomic_write_text($path, $blob, mode => 0600);
    return scalar @{$records};
}

sub write_json_atomic {
    my ($path, $data, $guard_base) = @_;
    _guard($path, $guard_base);
    CWF::ArtefactHelpers::atomic_write_text(
        $path, json_encoder()->encode($data) . "\n", mode => 0600);
    return 1;
}

sub unit_id {
    my ($path, $line, $name) = @_;
    croak 'unit_id: path required'  unless defined $path && length $path;
    croak 'unit_id: line required'  unless defined $line;
    $name = '__ANON__' unless defined $name && length $name;
    return "$path:$line:$name";
}

# sha256 hex over the file's raw bytes, delegated to the shared helper so this task does
# not add a third in-repo definition (CWF::ArtefactHelpers::compute_file_sha256 already
# declares itself to match CWF::Validate::Security::_sha256). The helper returns '' for
# an unreadable file; a stamp is load-bearing here, so an empty return is promoted to a
# croak rather than propagated as a valid-looking value.
sub stage_stamp {
    my ($path) = @_;
    my $hex = CWF::ArtefactHelpers::compute_file_sha256($path);
    croak "stage_stamp: cannot hash $path" unless defined $hex && length $hex;
    return $hex;
}

1;
