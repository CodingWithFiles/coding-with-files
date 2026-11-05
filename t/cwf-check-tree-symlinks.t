#!/usr/bin/env perl
#
# cwf-check-tree-symlinks.t — Tests the standalone symlink-escape guard:
# the ported _escapes_src/_collapse_dotdot logic (unit) and the CLI exit-code
# / STDERR contract over real symlink trees (integration).
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use POSIX ();
use JSON::PP;
use Digest::SHA qw(sha256_hex);
use lib "$FindBin::Bin/../.cwf/lib";
use CWF::IO ();
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file);
CWFTest::Fixtures::tap_utf8();

my $REPO   = File::Spec->rel2abs("$FindBin::Bin/..");
my $HELPER = "$REPO/.cwf/scripts/command-helpers/cwf-check-tree-symlinks";

sub write_file {
    my ($path, $content) = @_;
    CWFTest::Fixtures::write_file($path, $content);
}


# Run the helper as a CLI; capture exit status and STDERR.
sub run_helper {
    my (@roots) = @_;
    my ($exit, undef, $err) = CWFTest::Fixtures::run_cmd({}, $HELPER, @roots);
    return ($exit, $err);
}

# Load the helper as a library; the `main(@ARGV) unless caller();` guard
# keeps it from running. Subs land in main:: (no package declaration).
require "$REPO/.cwf/scripts/command-helpers/cwf-check-tree-symlinks";

# --- Unit: _escapes_src -----------------------------------------------------
subtest '_escapes_src: escape-logic unit cases' => sub {
    my $src   = '/tmp/cwf-src';
    my $entry = "$src/feature/x";
    ok( !main::_escapes_src($entry, '../pool/x',        $src), 'sibling pool/ allowed');
    ok( !main::_escapes_src($entry, 'inner',            $src), 'same-dir entry allowed');
    ok(  main::_escapes_src($entry, '/etc/passwd',      $src), 'absolute target rejected');
    ok(  main::_escapes_src($entry, '../../etc/passwd', $src), 'parent-escape rejected');
    ok(  main::_escapes_src($entry, '../../..',         $src), 'multi-parent rejected');
    ok(  main::_escapes_src($entry, '..',               $src), 'source-root-equal rejected');
};

# --- CLI: clean tree --------------------------------------------------------
subtest 'CLI: clean multi-root tree exits 0' => sub {
    my $a = tempdir(CLEANUP => 1);
    my $b = tempdir(CLEANUP => 1);
    write_file("$a/pool/x", "x\n");
    make_path("$a/feature");
    symlink('../pool/x', "$a/feature/x") or die "symlink: $!";   # in-tree
    write_file("$b/y.txt", "y\n");
    symlink('y.txt', "$b/y") or die "symlink: $!";               # same-dir

    my ($exit, $err) = run_helper($a, $b);
    is($exit, 0, 'exit 0 on clean roots');
    is($err, '', 'no STDERR output');
};

# --- CLI: escaping symlink --------------------------------------------------
subtest 'CLI: escaping symlink under a root exits non-zero with message' => sub {
    my $a = tempdir(CLEANUP => 1);
    symlink('/etc/passwd', "$a/leak") or die "symlink: $!";

    my ($exit, $err) = run_helper($a);
    isnt($exit, 0, 'non-zero exit on absolute-target symlink');
    like($err, qr/refusing escaping symlink target: .*leak -> \/etc\/passwd/,
         'STDERR names the offending entry and target');
};

# --- CLI: per-root attribution ----------------------------------------------
subtest 'CLI: escape under the SECOND root is still caught' => sub {
    my $a = tempdir(CLEANUP => 1);   # clean
    my $b = tempdir(CLEANUP => 1);   # contains the escape
    write_file("$a/ok.txt", "ok\n");
    make_path("$b/feature");
    symlink('../../etc/passwd', "$b/feature/escape") or die "symlink: $!";

    my ($exit, $err) = run_helper($a, $b);
    isnt($exit, 0, 'non-zero: second root is walked against itself');
    like($err, qr/refusing escaping symlink target: .*escape/, 'names the escape');
};

# --- CLI: in-tree pool-pointing symlink allowed -----------------------------
subtest 'CLI: pool-pointing symlink is preserved (exit 0)' => sub {
    my $a = tempdir(CLEANUP => 1);
    make_path("$a/pool");
    make_path("$a/feature");
    write_file("$a/pool/x", "pool\n");
    symlink('../pool/x', "$a/feature/x") or die "symlink: $!";

    my ($exit, $err) = run_helper($a);
    is($exit, 0, 'exit 0: subdir-spanning in-tree target allowed');
    is($err, '', 'no STDERR output');
};

# --- CLI: usage error -------------------------------------------------------
subtest 'CLI: no roots is a usage error (exit 2)' => sub {
    my ($exit, $err) = run_helper();
    is($exit, 2, 'exit 2 with no arguments');
    like($err, qr/Usage:/, 'prints usage');
};

# Note: the readlink-failure fail-closed branch (defined-guard in check_root)
# cannot be triggered deterministically — lstat reporting -l while readlink
# fails is a TOCTOU/permission race, not reproducible portably. It is covered
# by inspection: the `unless (defined $link)` guard exits 1 before any further
# processing, mirroring the original `readlink(...) // die_msg`.

# --- TC-7: integrity coverage + tamper detection ---------------------------
subtest 'TC-7 (Task 161): guard is in the ledger and tamper-detected' => sub {
    # (a) ledger entry exists and matches the on-disk helper.
    my $ledger = CWFTest::Fixtures::must_read_json("$REPO/.cwf/security/script-hashes.json");
    my $entry  = $ledger->{scripts}{'cwf-check-tree-symlinks'};
    ok($entry, 'cwf-check-tree-symlinks has a script-hashes.json entry');
    is($entry->{path}, '.cwf/scripts/command-helpers/cwf-check-tree-symlinks', 'recorded path');
    is($entry->{permissions}, '0500', 'recorded permissions 0500');
    # Bytes: the sha256 is over the file's octets.
    is($entry->{sha256}, sha256_hex(CWFTest::Fixtures::must_read_bytes($HELPER)),
       'recorded sha256 matches the on-disk helper');

    # (b) The guard is auto-reviewed by the exec-phase security review because,
    # as of Task 174, security-review-changeset reviews EVERY changed file —
    # there is no longer an @CWF_INTERNAL_PREFIXES allow-list to be a member of.
    # The former "prefix-covered" assertion is now vacuous and was removed.

    # (c) tamper detection via the real validator on a tempdir fixture.
    require CWF::Validate::Security;
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/.cwf/security", "$tmp/.cwf/scripts/command-helpers");
    my $dst = "$tmp/.cwf/scripts/command-helpers/cwf-check-tree-symlinks";
    # Bytes: a byte-identical copy, recorded by a sha256 over its octets.
    CWFTest::Fixtures::write_file_bytes($dst, CWFTest::Fixtures::must_read_bytes($HELPER), 0500);
    write_file("$tmp/.cwf/security/script-hashes.json",
        JSON::PP->new->encode({ scripts => { 'cwf-check-tree-symlinks' => {
            path        => '.cwf/scripts/command-helpers/cwf-check-tree-symlinks',
            sha256      => sha256_hex(CWFTest::Fixtures::must_read_bytes($dst)),
            permissions => '0500',
        } } }));
    is(scalar(CWF::Validate::Security::validate($tmp)), 0, 'clean fixture → no violations');

    chmod 0700, $dst;   # 0500 is read-only; make writable to tamper
    my ($ok, $why) = CWF::IO::append_text($dst, "# tamper\n", create => 1);
    $ok or die "append $dst: $why";
    chmod 0500, $dst;
    my @v = CWF::Validate::Security::validate($tmp);
    ok(scalar @v > 0,            'tampered helper → violation reported');
    is($v[0]{field}, 'sha256',   'violation field = sha256');
};

# --- TC-FIXTURE-HYGIENE -----------------------------------------------------
subtest 'no API keys / model names in test fixtures' => sub {
    my $self = read_file("$FindBin::Bin/cwf-check-tree-symlinks.t");
    unlike($self, qr/sk-(ant|live)-[a-z0-9]/, 'no live API keys');
    unlike($self, qr/(claude|gpt)-[0-9]/i,    'no real model names');
};

done_testing();
