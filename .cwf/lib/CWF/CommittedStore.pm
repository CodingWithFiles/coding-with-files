package CWF::CommittedStore;
#
# CWF::CommittedStore - a JSON store that is applied only as committed at HEAD
# (Task 287). Generic: the caller passes the file and the parser, so this module
# knows no file name and no schema. Shared by the phase-set approvals
# (CWF::PhaseSetHistory) and the phase baseline (CWF::PhaseBaseline).
#
# THE COMMITTED COPY AT HEAD, ONLY. An entry is applied once it is in a commit,
# so it is in a reviewable changeset. A working-tree copy that differs (or exists
# with none committed, or is a symlink or directory) is flagged uncommitted and
# never applied. Any shape problem fails closed: unreadable, nothing applied.
#
# A $parser takes the octets and returns (\@entries), or (undef, $reason) with a
# short fixed reason that never echoes the store's text.
#

use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename ();
use CWF::Common qw(pinned_git);
use CWF::IO qw(read_bytes);

our @EXPORT_OK = qw(load load_worktree);

my $MAX = 1_048_576;
my $WHY = qr/\A[a-z][a-z ]{0,39}\z/a;

# load($git_root, $rel, $parser) ->
#   { state => ok | none | unreadable, entries => [ ... ], uncommitted => 0|1,
#     why => undef | a fixed reason (unreadable only) }
#
# `none` means no committed copy. On an unborn HEAD that is the answer (a new
# install before its first commit), with any worktree file flagged uncommitted.
# Every other git failure is `unreadable`: a store that cannot be read is never
# read as absent.
sub load {
    my ($git_root, $rel, $parser) = @_;
    my $res = { state => 'none', entries => [], uncommitted => 0, why => undef };

    my ($work, $wwhy) = read_bytes("$git_root/$rel", max => $MAX);
    my $work_exists = defined $work || $wwhy ne 'absent';

    my ($ls, $lc) = pinned_git($git_root, 'ls-tree', '-z', 'HEAD', '--', $rel);
    if ($lc != 0) {
        # Exit 1 is `--verify -q`'s "no such ref": an unborn HEAD. Anything
        # else (git missing, 128 for a broken repository) is a failure.
        my (undef, $hc) = pinned_git($git_root, 'rev-parse', '--verify', '-q', 'HEAD');
        return { %$res, uncommitted => ($work_exists ? 1 : 0) } if $hc == 1;
        return { %$res, state => 'unreadable', why => 'git failed' };
    }

    my $blob;
    if (length $ls) {
        my ($mode, $kind, $sha) = $ls =~ /\A([0-7]{6}) (\w+) ([0-9a-f]{40,64})\t/a;
        return { %$res, state => 'unreadable', why => 'not a regular file' }
            unless defined $mode && $mode eq '100644' && $kind eq 'blob';
        my ($b, $bc) = pinned_git($git_root, 'cat-file', 'blob', $sha);
        return { %$res, state => 'unreadable', why => 'git failed' } if $bc != 0;
        $blob = $b;
    }

    $res->{uncommitted} = 1
        if defined $blob ? (!defined $work || $work ne $blob) : $work_exists;

    return $res unless defined $blob;
    my ($entries, $why) = $parser->($blob);
    # A parser's reason is printed as given, so its shape is enforced here: at
    # most 40 lowercase letters and spaces, so no control bytes, markup or bulk.
    # It does not limit wording: a parser must still return only fixed phrases.
    $why = 'does not parse' unless defined $why && $why =~ $WHY;
    return { %$res, state => 'unreadable', why => $why } unless $entries;
    return { %$res, state => 'ok', entries => $entries };
}

# load_worktree($path, $parser) -> \@entries, [] when the file is absent. The
# edit read both writers share: dies with [CWF] ERROR: when the file does not
# parse or cannot be read, so a writer never replaces a store it could not read.
sub load_worktree {
    my ($path, $parser) = @_;
    my $name = File::Basename::basename($path);
    my ($octets, $why) = read_bytes($path, max => $MAX);
    unless (defined $octets) {
        return [] if $why eq 'absent';
        die "[CWF] ERROR: $name cannot be read: "
          . ($why eq 'symlink'     ? 'it is a symlink'
           : $why eq 'not-regular' ? 'it is not a regular file'
           :                         $why) . "\n";
    }
    my ($entries) = $parser->($octets);
    die "[CWF] ERROR: $name does not parse; fix or remove it first\n" unless $entries;
    return $entries;
}

1;
