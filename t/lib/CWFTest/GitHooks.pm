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

our @EXPORT_OK = qw(install_dispatcher write_hashes);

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
    my $lib = "$root/.cwf/lib";
    find({ no_chdir => 1, wanted => sub {
        return unless -f $_;
        my $rel = File::Spec->abs2rel($_, $lib);
        my $to  = "$repo/.cwf/lib/$rel";
        make_path(dirname($to));
        copy($_, $to) or die "copy $_: $!";
    } }, $lib);
    return $dest;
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
    write_file("$root/.cwf/security/script-hashes.json",
               JSON::PP->new->canonical->encode({ templates => \%section }));
    return;
}

1;
