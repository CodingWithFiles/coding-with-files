package CWF::KeptPaths;
#
# CWF::KeptPaths - the files an update keeps in the owner's tree (Task 313.3).
#
# Two kinds: CwF's runtime files (the install manifest's gitignore-entries lines
# under the four installed directories: the task stack, the update lock, the
# logs, and the per-plugin settings.local.json), and the hook's checked-in
# tool-check layers, which an owner may commit. An update must neither refuse on
# them, nor delete them, nor let a release overwrite them.
#
# The manifest is release-controlled input, and these paths end up in
# paste-ready shell commands, so runtime_matchers accepts only a narrow
# component shape: a `*` (exactly one component) is the only pattern. A name
# read from disk under a `*` can still hold anything; callers that print one
# check it again.
#
# Every walk uses lstat on each leading component: a link or a non-directory
# where a directory is expected is reported as itself and never followed.

use strict;
use warnings;
use utf8;
use Exporter 'import';
use JSON::PP ();
use CWF::IO ();
use CWF::Upstream ();

our @EXPORT_OK = qw(runtime_matchers lock_matchers update_lock layer_paths present is_runtime
                    release_hits safe_component);

# The hook's checked-in layers: .cwf/tool-check/<dir>/settings.json for each
# plugin's directory. Mirrors PLUGINS and plugin_dir in
# .cwf/scripts/hooks/pretooluse-bash-tool-check; t/kept-paths.t holds them equal.
my @PLUGIN_DIRS = ('bash', 'agent-scope');

my $UPDATE_LOCK = '.cwf/.update.lock';

sub safe_component {
    my ($c) = @_;
    return defined $c && $c =~ /\A[A-Za-z0-9._-]+\z/ && $c ne '.' && $c ne '..';
}

# The update lock's repo-relative path: cwf-manage locks it, and every run
# creates it, so it is never a file an update created.
sub update_lock { return $UPDATE_LOCK }

# The runtime matchers from a manifest's bytes, as arrayrefs of components.
# Dies on a manifest that does not parse or a line of the wrong shape.
sub runtime_matchers {
    my ($bytes) = @_;
    my $data = JSON::PP->new->decode(CWF::IO::decode_text($bytes, 'the install manifest'));
    die "install manifest has no artefacts list\n"
        unless ref $data eq 'HASH' && ref $data->{artefacts} eq 'ARRAY';
    my ($entry) = grep { ref $_ eq 'HASH' && ($_->{id} // '') eq 'gitignore-entries' }
                  @{ $data->{artefacts} };
    return lock_matchers() unless $entry;
    die "install manifest gitignore-entries has no lines list\n" unless ref $entry->{lines} eq 'ARRAY';
    my %dest = map { $_ => 1 } CWF::Upstream::dests();
    my @m;
    for my $line (@{ $entry->{lines} }) {
        die "install manifest gitignore-entries holds a non-string line\n" if ref $line || !defined $line;
        my @c = split m{/}, $line, -1;
        # An anchored line naming one of the four directories is not skipped
        # silently: its file would drop out of the kept set and be cleared.
        die "install manifest gitignore-entries line is anchored; write it without the leading /: "
          . CWF::IO::display($line) . "\n" if @c > 2 && $c[0] eq '' && $dest{ $c[1] };
        next unless @c > 1 && $dest{ $c[0] };
        for my $c (@c[1 .. $#c]) {
            next if $c eq '*';
            die "install manifest gitignore-entries line is not a plain path: "
              . CWF::IO::display($line) . "\n" unless safe_component($c);
        }
        push @m, \@c;
    }
    # The update lock is always kept: cwf-manage creates it before the
    # clean-tree check, whatever a manifest lists.
    push @m, @{ lock_matchers() } unless grep { join('/', @$_) eq $UPDATE_LOCK } @m;
    return \@m;
}

# The matchers for an install with no manifest: only the update lock.
sub lock_matchers { return [[ split m{/}, $UPDATE_LOCK ]] }

sub layer_paths { return map { ".cwf/tool-check/$_/settings.json" } @PLUGIN_DIRS }

sub _all_matchers {
    my ($m) = @_;
    return (@$m, map { [ split m{/} ] } layer_paths());
}

sub _match {
    my ($mt, $path) = @_;
    my @c = split m{/}, $path, -1;
    return 0 unless @c == @$mt;
    for my $i (0 .. $#c) {
        return 0 unless length $c[$i];
        next if $mt->[$i] eq '*';
        return 0 unless $c[$i] eq $mt->[$i];
    }
    return 1;
}

sub is_runtime {
    my ($path, $m) = @_;
    for my $mt (@$m) { return 1 if _match($mt, $path) }
    return 0;
}

# Every kept path present under $root: rel => { type, leaf }. type is file,
# link, dir or other; leaf is 0 for a leading component reported in place of
# the paths under it.
sub present {
    my ($root, $m) = @_;
    return _present_list($root, _all_matchers($m));
}

sub _present_list {
    my ($root, @matchers) = @_;
    my %found;
    _walk($root, '', $_, 0, \%found) for @matchers;
    return \%found;
}

sub _walk {
    my ($root, $prefix, $mt, $i, $found) = @_;
    my @names;
    if ($mt->[$i] eq '*') {
        my $dir = length $prefix ? "$root/$prefix" : $root;
        opendir(my $dh, $dir) or die "cannot list $dir: $!\n";
        @names = sort grep { $_ ne '.' && $_ ne '..' } readdir $dh;
        closedir $dh;
    } else {
        @names = ($mt->[$i]);
    }
    my $leaf = $i == $#$mt;
    for my $n (@names) {
        my $rel = length $prefix ? "$prefix/$n" : $n;
        unless (lstat "$root/$rel") {
            next if $!{ENOENT};
            die "cannot inspect $root/$rel: $!\n";
        }
        my $type = -l _ ? 'link' : -d _ ? 'dir' : -f _ ? 'file' : 'other';
        if ($leaf) {
            $found->{$rel} = { type => $type, leaf => 1 };
        } elsif ($type ne 'dir') {
            $found->{$rel} = { type => $type eq 'link' ? 'link' : 'other', leaf => 0 };
        } else {
            _walk($root, $rel, $mt, $i + 1, $found);
        }
    }
    return;
}

# The release paths under $clone that sit at a kept path, mapped back through
# @pairs ([src, dest]). Sorted. The one implementation of the FR3 check, run by
# cwf-manage against the clone and by cwf-laydown-prepare against its source.
sub release_hits {
    my ($clone, $m, @pairs) = @_;
    my %src_of = map { $_->[1] => $_->[0] } @pairs;
    my @src_m;
    for my $mt (_all_matchers($m)) {
        my $src = $src_of{ $mt->[0] } // next;
        push @src_m, [ (split m{/}, $src), @$mt[1 .. $#$mt] ];
    }
    return sort keys %{ _present_list($clone, @src_m) };
}

1;
