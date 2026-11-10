package Analysis;
#
# Analysis - the parts every Task 304 analysis script shares: paths, the
# bounded --out, TSV text, the errors file with its fatal threshold, and git.
#
# Task-local and read-only over the corpus (c- D12, Constraints FR4(e)): never
# promote it into .cwf/ without a security review.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use Cwd ();
use File::Basename ();
use File::Spec;
use Digest::SHA qw(sha256_hex);
use CWF::IO qw(write_text read_text);
use CWF::Common qw(record_free_text_ok capture_git git_failed $LINE_BREAKING);

our @EXPORT_OK = qw(
    TASK_REL repo_root analysis_dir out_dir fatal guarded git_records
    tsv_text fmt_num new_run read_tsv seeded_order SEED packet_id
    $GRADE_RE $REWORK_RE $CLASS_RE @FIX_EXCLUDE @NON_TOOL_PARTS $NAME_RE
);

# Transcript content parts that cannot carry a tool call. Every other part type
# counts as a tool: the packet collector and the judge tool audit share this list,
# and $NAME_RE, which decides whether an odd type or tool name is reported or
# reported as `unnamed`.
our @NON_TOOL_PARTS = qw(text thinking redacted_thinking);
our $NAME_RE = qr/\A[A-Za-z0-9_-]{1,64}\z/;

# The codebook's value sets (rubric.md § Grade), shared by the packet maker that
# accepts a grader's reply and the deriver that reads it back.
our $GRADE_RE  = qr/\A(?:invalid|minor|major|ungradeable \([a-z0-9][a-z0-9 -]{0,39}\))\z/;
our $REWORK_RE = qr/\A(?:new-code|old-code|oscillation|undeterminable \([a-z0-9][a-z0-9 -]{0,39}\))\z/;
our $CLASS_RE  = qr/\A[a-z0-9]+(?:-[a-z0-9]+){0,5}\z/;

# What "the previous round's fix" leaves out: the review records themselves, and
# data files. The graders' diff and the cost proxy both use it.
our @FIX_EXCLUDE = (':(exclude)*-reviews/*', ':(exclude)*.tsv');

# scope.md § Revision: the seed every two-pass draw and packet id uses.
use constant SEED => '5f201d8d85eb';

# packet_id("<task>:<phase>:<run_key>:<lens>:<finding>") -> the opaque id a
# grader sees (c- D14); recomputable, so no map from id to finding is kept.
sub packet_id { return substr(sha256_hex(SEED . ":$_[0]"), 0, 16) }

use constant TASK_REL =>
    'implementation-guide/304-discovery-assess-re-review-limit-and-finding-relevance';

# The tree this module lives in, not find_git_root: that returns the main
# checkout even from a worktree (d- Files to Modify).
my $ROOT = Cwd::realpath(File::Spec->catdir(
    File::Basename::dirname(Cwd::realpath(__FILE__)), ('..') x 4));

sub repo_root    { return $ROOT }
sub analysis_dir { return File::Spec->catdir($ROOT, TASK_REL, 'analysis') }

# fatal($msg[, $run]) - the run's errors file (if any), no data, exit 1.
sub fatal {
    my ($msg, $run) = @_;
    $run->_write_errors if $run;
    print STDERR "[304] ERROR: $msg\n";
    exit 1;
}

# guarded($code) -> (1, @result) or (0). $@ is never read: on a corpus or
# transcript call it can quote the offending text (d- Code Changes, Die).
sub guarded {
    my ($code) = @_;
    my @r;
    return (1, @r) if eval { @r = $code->(); 1 };
    return (0);
}

# out_dir($given) -> an absolute directory under analysis/, or fatal. Resolved
# through the nearest existing ancestor, so a symlink cannot carry it outside;
# nothing is created before the check.
sub out_dir {
    my ($given) = @_;
    my $base = Cwd::realpath(analysis_dir()) // fatal('analysis directory missing');
    my $abs = File::Spec->rel2abs(defined $given ? $given : 'data', $base);
    my @parts = File::Spec->splitdir($abs);
    fatal('--out may not contain ..') if grep { $_ eq '..' } @parts;
    my @rest;
    my $probe = $abs;
    until (-e $probe) {
        unshift @rest, File::Basename::basename($probe);
        $probe = File::Basename::dirname($probe);
    }
    my $real = Cwd::realpath($probe) // fatal('--out cannot be resolved');
    my $resolved = File::Spec->catdir($real, @rest);
    fatal('--out must be under the analysis directory')
        unless $resolved eq $base || index($resolved, "$base/") == 0;
    return $resolved;
}

# git_records($repo, $sep, @args) -> records split on $sep; fatal on failure.
# git in list form only; a NUL-separated form is used wherever git has one.
sub git_records {
    my ($repo, $sep, @args) = @_;
    my ($out, $code, $detail) = capture_git({ chdir => $repo, stderr => 'discard' }, @args);
    fatal(git_failed($args[0], $code, $detail)) if $code != 0;
    return grep { length } split /\Q$sep\E/, $out;
}

sub fmt_num { return sprintf '%.4f', $_[0] }

# read_tsv($path, %o) -> [ { col => cell, _row => line number } ]; fatal when
# unreadable, except an absent file under optional => 1, which reads as no rows.
sub read_tsv {
    my ($path, %o) = @_;
    my ($t, $why) = read_text($path);
    if (!defined $t) {
        return [] if $o{optional} && $why eq 'absent';
        fatal("cannot read " . File::Basename::basename($path) . " ($why)", $o{run});
    }
    my ($head, @rows) = split /\n/, $t;
    my @cols = split /\t/, $head // '';
    my $n = 1;
    return [ map { $n++; my %h; @h{@cols} = split /\t/, $_, -1; $h{_row} = $n; \%h } @rows ];
}

# seeded_order($seed, @keys) -> @keys in sha256 order of "<seed>:<key>" (c- D4).
sub seeded_order {
    my ($seed, @keys) = @_;
    return map { $_->[1] } sort { $a->[0] cmp $b->[0] } map { [sha256_hex("$seed:$_"), $_] } @keys;
}

# tsv_text(\@cols, \@rows, keys => N, free => [col...]) -> ($text, \@rejects).
# Rows sorted on the first N columns then the whole row. A cell with a line
# break, or a free-text cell record_free_text_ok refuses, rejects its row as
# [$row, "field-invalid:<col>"]: the row is reported, never written altered.
sub tsv_text {
    my ($cols, $rows, %o) = @_;
    my %free = map { $_ => 1 } @{ $o{free} || [] };
    my $nkeys = $o{keys} || 1;
    my (@ok, @rejects);
    ROW: for my $row (@$rows) {
        my @cells = map { defined $_ ? "$_" : '' } @$row;
        for my $i (0 .. $#$cols) {
            my $c = $cells[$i] // '';
            my $bad = $c =~ /\t/ || $c =~ $LINE_BREAKING
                   || ($free{ $cols->[$i] } && length $c && !record_free_text_ok($c));
            if ($bad) { push @rejects, [\@cells, "field-invalid:$cols->[$i]"]; next ROW }
        }
        push @ok, \@cells;
    }
    my $sortkey = sub { join("\t", @{ $_[0] }[0 .. $nkeys - 1]) . "\n" . join("\t", @{ $_[0] }) };
    my @sorted = map { $_->[1] } sort { $a->[0] cmp $b->[0] } map { [$sortkey->($_), $_] } @ok;
    my $text = join('', map { join("\t", @$_) . "\n" } [@$cols], @sorted);
    return ($text, \@rejects);
}

# --- A run: attempted records, errors, and the data files it will write ------

sub new_run {
    my (%o) = @_;
    return bless { name => $o{name}, dir => $o{dir}, attempted => 0,
                   errors => [], files => [] }, __PACKAGE__;
}

sub dir { return $_[0]{dir} }
sub error_count { return scalar grep { !$_->[2] } @{ $_[0]{errors} } }

sub attempt { $_[0]{attempted} += ($_[1] // 1); return }

# error($source, $code): $source is repo-relative, `session-<n>`, or
# `<file>:<key>`; never corpus text.
sub error { push @{ $_[0]{errors} }, [$_[1], $_[2]]; return }

# note($source, $code): an errors-file row that the threshold does not count.
sub note { push @{ $_[0]{errors} }, [$_[1], $_[2], 'note']; return }

sub file { push @{ $_[0]{files} }, [$_[1], $_[2]]; return }

sub errors_path { return File::Spec->catfile($_[0]{dir}, "$_[0]{name}.errors.tsv") }

sub _write_errors {
    my ($self) = @_;
    my ($text) = tsv_text([qw(source code)], [ map { [ @$_[0, 1] ] } @{ $self->{errors} } ], keys => 2);
    write_text($self->errors_path, $text, mode => 0600);
    return;
}

# A systematic failure is fatal (c- Script interface): any one code on more
# than 10 % of the records attempted, or library-croak on more than 3.
sub threshold_breach {
    my ($self) = @_;
    my %n;
    $n{ $_->[1] }++ for grep { !$_->[2] } @{ $self->{errors} };
    return "library-croak on $n{'library-croak'} records"
        if ($n{'library-croak'} // 0) > 3;
    for my $code (sort keys %n) {
        return "$code on $n{$code} of $self->{attempted} records"
            if $n{$code} * 10 > $self->{attempted};
    }
    return;
}

sub finish {
    my ($self) = @_;
    if (my $why = $self->threshold_breach) { fatal("systematic failure: $why", $self) }
    $self->_write_errors;
    write_text(File::Spec->catfile($self->{dir}, $_->[0]), $_->[1], mode => 0600)
        for @{ $self->{files} };
    return;
}

1;
