package CWF::Upstream;
#
# CWF::Upstream - which of a window's changed CwF-owned paths are exactly what
# the installed release lays down (Task 309). security-review-changeset sets
# those paths aside as the `derived-upstream` exclusion class, so an upgrade's
# vendored laydown is not reviewed line by line.
#
# THE TRUST ROOT IS A COMMIT ID, NOT A NAME. A path is upstream only when its
# mode and object id equal the entry at its source path in the release commit
# that the install record (`.cwf/version`, cwf_sha) names. Nothing here reads a
# glob, a config key or a list from the release: the path sets below are fixed.
#
# Stated residual: an orphan commit made locally and named by the record is
# trusted. That needs no plumbing: `git checkout --orphan` and an ordinary
# `git commit` make one, as does `git commit-tree`. A commit that shares
# history with HEAD is refused. The helper prints the residual on every
# set-aside (`upstream-residual`).
#
# Only an install that predates the task can set anything aside: the record
# must already be in the task's start: the derived chain start where seals judge
# the task, else its Baseline Commit (the gate). Until the gate
# passes, every outcome is `none` with no note, so a source repository or a
# first install gets exactly the review it got before this module existed.
#
# Every git call is pinned_git with hooks off: replace refs, grafts and a
# shallow file cannot change what is read, and a failure is a cause, never a die.

use strict;
use warnings;
use utf8;
use Exporter 'import';
use CWF::Common ();
use CWF::TaskState ();

our @EXPORT_OK = qw(classify parse_install_record ref_ok source_pairs source_of
                    never_set_aside dests);

# Mirrors CWF_PAIRS in scripts/install.bash; t/upstream-pins.t holds them equal.
my @PAIRS = (['.cwf', '.cwf'], ['.claude/skills', '.cwf-skills'],
             ['.claude/rules', '.cwf-rules'], ['.claude/agents', '.cwf-agents']);

# Always reviewed, even when equal to the release (FR5): the record that names
# the release, and the two records that vouch for the files.
my %NEVER = map { $_ => 1 }
    ('.cwf/version', '.cwf/security/script-hashes.json', '.cwf/install-manifest.json');

my $SHA_RE = $CWF::Common::REV_RE;

sub source_pairs { return map { [@$_] } @PAIRS }

# The four installed directories, in pair order.
sub dests { return map { $_->[1] } @PAIRS }

sub never_set_aside { return $NEVER{ $_[0] } ? 1 : 0 }

# The release path an installed path came from, or undef if CwF does not own it.
sub source_of {
    my ($path) = @_;
    for my $p (@PAIRS) {
        my ($src, $dst) = @$p;
        return $src . substr($path, length $dst) if index($path, "$dst/") == 0;
    }
    return undef;
}

# The key=value install record. Strict, because a looser reading could only
# set more aside: blank lines are skipped, and any other line that is not
# `key=value`, or a key given twice, makes the whole record unreadable (empty).
sub parse_install_record {
    my ($text) = @_;
    my %r;
    for my $line (split /^/, $text // '') {
        $line =~ s/\n\z//;
        next unless length $line;
        my ($k, $v) = $line =~ /\A(\w+)=(.*)\z/a or return ();
        return () if exists $r{$k};
        $r{$k} = $v;
    }
    return %r;
}

# Whether a recorded ref may be echoed in the helper's own `note` line: a
# release tag, `v<major>.<minor>.<patch>`, and nothing else. The record is
# author-editable, and a note carries more weight with a reviewer than diff
# text, so a free-form ref (a branch, a phrase) is left out, never echoed.
sub ref_ok {
    my ($ref) = @_;
    return defined $ref && $ref =~ /\Av[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}\z/a ? 1 : 0;
}

sub _git {
    my ($root, @args) = @_;
    my ($out, $code) = CWF::Common::pinned_git($root, '-c', 'core.hooksPath=/dev/null', @args);
    return ($out // '', $code);
}

# { "$path" => "$mode $id" } for `ls-tree -r -z` output, or undef if unreadable.
sub _tree_entries {
    my ($out) = @_;
    my %e;
    for my $rec (grep { length } split /\0/, $out) {
        my ($mode, $id, $path) = $rec =~ /\A([0-7]{6}) \w+ ([0-9a-f]+)\t(.+)\z/sa or return undef;
        $e{$path} = "$mode $id";
    }
    return \%e;
}

sub _blob {
    my ($root, $spec, @opt) = @_;
    my ($out, $code) = _git($root, @opt, 'cat-file', 'blob', $spec);
    return $code ? undef : $out;
}

# The release the task start's install record names, or undef: the gate.
# Every failure is silent, by FR3. On a partial clone the blob reads carry
# --no-lazy-fetch, so a missing object fails the gate instead of fetching; a
# git too old for the option rejects it, which fails the gate the same way.
sub _gate {
    my ($root, $anchor, $task_plan, $partial, $given) = @_;
    my @nl = $partial ? ('--no-lazy-fetch') : ();
    # The caller's start where seals judge the task (Task 326 D7): passed, even
    # undef, means use it and read no line; undef sets nothing aside.
    my $base;
    if ($given) { $base = ${$given} }
    else {
        my $plan = _blob($root, "$anchor:$task_plan", @nl) // return undef;
        ($base) = CWF::TaskState::baseline_from_lines([split /^/, $plan]);
    }
    return undef unless defined $base && $base =~ $SHA_RE;
    my (undef, $anc) = _git($root, 'merge-base', '--is-ancestor', "$base^{commit}", 'HEAD');
    return undef if $anc;
    my %rec = parse_install_record(_blob($root, "$base^{commit}:.cwf/version", @nl) // return undef);
    return defined $rec{cwf_sha} && $rec{cwf_sha} =~ $SHA_RE ? $rec{cwf_sha} : undef;
}

sub _none        { return { state => 'none', paths => [] } }
sub _unavailable { return { state => 'unavailable', cause => $_[0], paths => [] } }

# classify(git_root => $dir, anchor => $commit, end => $tree, task_plan => $rel
#          [, baseline => $start])  - baseline: the derived start (Task 326 D7)
#   -> { state => none|unavailable|ok, cause, ref, sha, paths => [...] }
# In c- D3's order: changed paths, partial clone, gate, causes, release reads.
sub classify {
    my (%a) = @_;
    my $root = $a{git_root};
    my @dests = map { $_->[1] } @PAIRS;

    # 1. What changed under the CwF-owned trees. Held, not reported, on failure:
    # only a task past the gate may print anything.
    my ($diff, $dc) = _git($root, 'diff-tree', '-r', '-z', '--no-renames',
                           $a{anchor}, $a{end}, '--', @dests);
    my $held = $dc ? 'git-failed-diff-tree' : undef;
    my @changed;    # [ $path, $status, "$oldmode $oldid", "$newmode $newid" ]
    unless ($held) {
        my @f = split /\0/, $diff;
        while (@f) {
            my $meta = shift @f;
            my $path = shift @f;
            my ($om, $nm, $oi, $ni, $st) =
                $meta =~ /\A:([0-7]{6}) ([0-7]{6}) ([0-9a-f]+) ([0-9a-f]+) ([A-Z])\z/a
                or do { $held = 'git-failed-diff-tree'; last };
            push @changed, [$path, $st, "$om $oi", "$nm $ni"];
        }
        return _none() unless $held || @changed;
    }

    # 2. A partial clone would fetch on a missing object: config only, no read.
    my ($cfg, $cc) = _git($root, 'config', '--get-regexp',
                          '^(extensions\.partialclone|remote\..*\.promisor)$');
    my $partial = $cc == 0 && length $cfg;
    if ($cc && $cc != 1) {
        $held //= 'git-failed-config';
        $partial = 1;    # unknown: read the gate as if it were, so nothing fetches
    }

    # 3. The gate. A missing object on a partial clone fails it, silently.
    my $old = _gate($root, $a{anchor}, $a{task_plan}, $partial,
                    exists $a{baseline} ? \$a{baseline} : undef);
    return _none() unless defined $old;

    # 4. Past the gate: every failure from here is one named cause.
    return _unavailable($held) if $held;
    return _unavailable('partial-clone') if $partial;

    my ($ls, $lc) = _git($root, 'ls-tree', '-z', $a{end}, '--', '.cwf/version');
    return _unavailable('git-failed-ls-tree') if $lc;
    return _unavailable('record-absent') unless length $ls;
    my $text = _blob($root, "$a{end}:.cwf/version");
    return _unavailable('git-failed-cat-file') unless defined $text;
    my %rec = parse_install_record($text);
    return _unavailable('record-unreadable') unless defined $rec{cwf_sha};
    my $sha = $rec{cwf_sha};
    return _unavailable('sha-malformed') unless $sha =~ $SHA_RE;
    my ($type, $tc) = _git($root, 'cat-file', '-t', $sha);
    return _unavailable('commit-absent') if $tc || $type ne "commit\n";
    # A release comes from CwF's history, never this repository's: a commit
    # that shares history with HEAD is one anyone here could have made with an
    # ordinary `git commit` on any branch, so the record does not get to name
    # it. An orphan commit made locally remains: the stated residual.
    my (undef, $mc) = _git($root, 'merge-base', $sha, 'HEAD');
    return _unavailable('release-in-history') if $mc == 0;
    return _unavailable('git-failed-merge-base') if $mc != 1;

    # 5. What the release lays down. An empty listing never means "ships nothing".
    my @sources = map { $_->[0] } @PAIRS;
    my ($rel, $rc) = _git($root, 'ls-tree', '-r', '-z', $sha, '--', @sources);
    my $new = $rc ? undef : _tree_entries($rel);
    return _unavailable('release-unreadable') unless $new && %$new;

    # The release the Baseline's record names, for deletions only. Not local, or
    # unreadable, means every deletion is reviewed.
    my $prev = {};
    if (grep { $_->[1] eq 'D' } @changed) {
        my ($t, $c) = _git($root, 'cat-file', '-t', $old);
        if (!$c && $t eq "commit\n") {
            my ($o, $oc) = _git($root, 'ls-tree', '-r', '-z', $old, '--', @sources);
            $prev = (!$oc && _tree_entries($o)) || {};
        }
    }

    # 6. The per-path rule.
    my @paths;
    for my $c (@changed) {
        my ($path, $st, $was, $now) = @$c;
        next if never_set_aside($path);
        my $src = source_of($path) // next;
        if ($st eq 'D') {
            push @paths, $path
                if !exists $new->{$src} && defined $prev->{$src} && $prev->{$src} eq $was;
        }
        elsif (defined $new->{$src} && $new->{$src} eq $now) {
            push @paths, $path;
        }
    }
    return { state => 'ok', ref => $rec{cwf_ref}, sha => $sha, paths => \@paths };
}

1;
