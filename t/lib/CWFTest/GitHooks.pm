package CWFTest::GitHooks;
#
# Fixtures for the git hook dispatcher's tests (t/cwf-git-hook-dispatch.t,
# t/cwf-apply-artefacts-hooks.t, the .githooks cases in t/validate-security.t):
# the laid-down dispatcher and a recorded template manifest. General helpers
# (git isolation, run_cmd, write_file) live in CWFTest::Fixtures.
#
use strict;
use warnings;
use utf8;
use Exporter 'import';
use File::Basename qw(dirname);
use File::Copy qw(copy);
use File::Find qw(find);
use File::Path qw(make_path);
use File::Spec;
use JSON::PP;
use Digest::SHA qw(sha256_hex);
use CWFTest::Fixtures qw(write_file read_file repo_root);

our @EXPORT_OK = qw(install_dispatcher write_hashes copy_tree);

# Copy the dispatcher and .cwf/lib into $repo, as a laid-down install has them,
# so FindBin and `use lib` resolve inside the fixture.
sub install_dispatcher {
    my ($repo) = @_;
    my $root = repo_root();
    my $dest = "$repo/.cwf/scripts/command-helpers/cwf-git-hook-dispatch";
    make_path(dirname($dest));
    copy("$root/.cwf/scripts/command-helpers/cwf-git-hook-dispatch", $dest)
        or die "copy dispatcher: $!";
    chmod 0500, $dest;
    copy_tree("$root/.cwf/lib", "$repo/.cwf/lib");
    return $dest;
}

# Copy every regular file under $from to the same relative path under $to.
sub copy_tree {
    my ($from, $to) = @_;
    find({ no_chdir => 1, wanted => sub {
        return unless -f $_;
        my $dest = "$to/" . File::Spec->abs2rel($_, $from);
        make_path(dirname($dest));
        copy($_, $dest) or die "copy $_: $!";
    } }, $from);
    return;
}

# Record a script-hashes.json in $root covering every file under the githooks
# template dir, plus any extra (path => sha256) pairs.
sub write_hashes {
    my ($root, %extra) = @_;
    my %files;
    my $tdir = "$root/.cwf/templates/install/githooks";
    if (-d $tdir) {
        find({ no_chdir => 1, wanted => sub {
            return unless -f $_;
            my $rel = File::Spec->abs2rel($_, $root);
            $files{$rel} = sha256_hex(read_file($_));
        } }, $tdir);
    }
    %files = (%files, %extra);
    my $n = 0;
    my %section = map { ('t' . $n++) => { path => $_, sha256 => $files{$_} } } sort keys %files;
    CWF::IO::write_json("$root/.cwf/security/script-hashes.json",
                        { templates => \%section }, mode => 0600);
    return;
}

1;
