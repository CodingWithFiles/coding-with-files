#!/usr/bin/env perl
#
# t/githooks-copies.t - CWF::GitHooks::cwf_hook_copies and the bounded manifest
# read (Task 283.2, TC-O1..O5, FR13, D19): one status for each of CwF's hook
# copies, taken without opening anything through a link.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use POSIX ();
use Digest::SHA qw(sha256_hex);
use JSON::PP ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file read_file permissions_enforced mode_guard tap_utf8);
tap_utf8();
use CWF::GitHooks qw(cwf_hook_copies copy_sha256 dispatch_line load_template_hashes
                     TEMPLATE_DIR STUB_TEMPLATE);

my $STUB = "#!/bin/sh\n# cwf-git-hook-stub\nexec .cwf/scripts/command-helpers/cwf-git-hook-dispatch \"\${0##*/}\" \"\$@\"\n";
my $PART = "#!/bin/sh\necho cwf\n";
my $PKEY = TEMPLATE_DIR . '/post-checkout.d/10-cwf-x';
my %HASHES = (STUB_TEMPLATE() => sha256_hex($STUB), $PKEY => sha256_hex($PART));

# A work tree holding both copies, installed and matching.
sub tree {
    my $root = tempdir(CLEANUP => 1);
    write_file("$root/.githooks/post-checkout", $STUB, 0500);
    write_file("$root/.githooks/post-checkout.d/10-cwf-x", $PART, 0500);
    return $root;
}
# "kind:status[:why]" per copy, stub first.
sub statuses {
    my ($root, $hashes) = @_;
    return join ' ', map { "$_->{kind}:$_->{status}" . (defined $_->{why} ? ":$_->{why}" : '') }
                     @{ cwf_hook_copies($root, $hashes // \%HASHES) };
}
sub fifo_guard {
    # A FIFO opened for reading blocks until a writer appears; an alarm turns a
    # hang into a failure rather than a stuck test run.
    my ($code) = @_;
    local $SIG{ALRM} = sub { die "hung\n" };
    alarm 5;
    my $r = eval { $code->() };
    alarm 0;
    return $@ ? "died: $@" : $r;
}

subtest 'O1: statuses' => sub {
    my $root = tree();
    is(statuses($root), 'stub:ok part:ok', 'installed and matching');
    my $copies = cwf_hook_copies($root, \%HASHES);
    is_deeply([ map { $_->{dest} } @$copies ],
              [ '.githooks/post-checkout', '.githooks/post-checkout.d/10-cwf-x' ], 'dest paths');

    remove_tree("$root/.githooks");
    is(statuses($root), 'stub:missing part:missing', 'no .githooks/: every copy missing');

    $root = tree();
    unlink "$root/.githooks/post-checkout.d/10-cwf-x";
    is(statuses($root), 'stub:ok part:missing', 'the part absent');

    $root = tree();
    remove_tree("$root/.githooks/post-checkout.d");
    is(statuses($root), 'stub:ok part:missing', 'post-checkout.d absent');

    $root = tree();
    remove_tree("$root/.githooks/post-checkout.d");
    write_file("$root/.githooks/post-checkout.d", "x\n");
    like(statuses($root), qr/\Astub:ok part:modified:not a directory\z/, 'post-checkout.d a regular file');

    $root = tree();
    write_file("$root/.githooks/post-checkout.d/10-cwf-x", "$PART#\n", 0500);
    is(statuses($root), 'stub:ok part:modified', 'a one-byte edit to the part');
    $root = tree();
    write_file("$root/.githooks/post-checkout", "$STUB#\n", 0500);
    is(statuses($root), 'stub:modified part:ok', 'a one-byte edit to the stub, marker kept');
};

subtest 'O2: links and odd files are modified, never opened' => sub {
    my $root = tree();
    my $away = tempdir(CLEANUP => 1);
    rename "$root/.githooks", "$away/gh" or die $!;
    POSIX::mkfifo("$away/gh/post-checkout.d/10-cwf-x.fifo", 0600) or die $!;
    symlink "$away/gh", "$root/.githooks" or die $!;
    is(fifo_guard(sub { statuses($root) }),
       'stub:modified:symlinked directory part:modified:symlinked directory',
       'a symlinked .githooks holding identical files');

    $root = tree();
    rename "$root/.githooks/post-checkout.d", "$away/d" or die $!;
    symlink "$away/d", "$root/.githooks/post-checkout.d" or die $!;
    is(statuses($root), 'stub:ok part:modified:symlinked directory', 'a symlinked post-checkout.d');

    my $p = '.githooks/post-checkout.d/10-cwf-x';
    $root = tree();
    unlink "$root/$p";
    POSIX::mkfifo("$root/$p", 0700) or die $!;
    like(fifo_guard(sub { statuses($root) }), qr/part:modified:a symlink or not a regular file/, 'a FIFO');

    $root = tree();
    write_file("$away/real", $PART, 0500);
    unlink "$root/$p";
    symlink "$away/real", "$root/$p" or die $!;
    like(statuses($root), qr/part:modified:a symlink or not a regular file/, 'a symlink to identical bytes');

    $root = tree();
    write_file("$root/$p", "#" x (65 * 1024), 0500);
    like(statuses($root), qr/part:modified:larger than 65536 octets/, 'a 65 KiB file');

    SKIP: {
        $root = tree();
        skip 'permission bits not enforced here', 1 unless permissions_enforced("$root/.githooks");
        my $guard = mode_guard("$root/.githooks");
        chmod 0000, "$root/.githooks";
        like(statuses($root), qr/\Astub:modified:cannot be examined.* part:modified:cannot be examined/,
             'an unsearchable .githooks: modified, never missing');
    }
};

subtest 'O3: conflict, and the dispatcher line' => sub {
    my $root = tempdir(CLEANUP => 1);
    write_file("$root/.githooks", "not a directory\n");
    is(statuses($root), 'stub:conflict:not a directory part:conflict:not a directory',
       '.githooks a regular file');

    $root = tree();
    write_file("$root/.githooks/post-checkout", "#!/bin/sh\necho mine\n", 0700);
    is(statuses($root), 'stub:conflict part:ok', 'a project\'s own unmarked stub-path file');
    write_file("$root/.githooks/post-checkout",
               "#!/bin/sh\necho mine\n" . dispatch_line('post-checkout') . "\n", 0700);
    is(statuses($root), 'stub:ok part:ok', '...which calls the dispatcher itself');
    is(dispatch_line('post-checkout'),
       '.cwf/scripts/command-helpers/cwf-git-hook-dispatch post-checkout "$@"', 'dispatch_line');
};

subtest 'O4: manifest keys are validated before use' => sub {
    my $root = tree();
    my %h = (%HASHES,
             TEMPLATE_DIR . '/../../../etc.d/10-cwf-x' => 'a' x 64,
             TEMPLATE_DIR . '/not-a-hook.d/10-cwf-x'   => 'a' x 64,
             TEMPLATE_DIR . '/post-checkout.d/50-other' => 'a' x 64,
             TEMPLATE_DIR . '/post-checkout.d/10-cwf-x/../../x' => 'a' x 64);
    is_deeply([ map { $_->{dest} } @{ cwf_hook_copies($root, \%h) } ],
              [ '.githooks/post-checkout', '.githooks/post-checkout.d/10-cwf-x' ],
              '.., an unknown hook and a non-CwF part name are ignored');
    is_deeply(cwf_hook_copies($root, { STUB_TEMPLATE() => $HASHES{ STUB_TEMPLATE() } }), [],
              'a manifest with no hook part: an empty list');
};

subtest 'O5: the manifest read is bounded and never follows a link' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $m = "$root/.cwf/security/script-hashes.json";
    write_file($m, JSON::PP->new->encode({ t => { a => { path => $PKEY, sha256 => $HASHES{$PKEY} } } }));
    my ($h) = load_template_hashes($root);
    is($h->{$PKEY}, $HASHES{$PKEY}, 'a regular manifest reads');

    unlink $m;
    POSIX::mkfifo("$root/fifo", 0600) or die $!;
    symlink "$root/fifo", $m or die $!;
    my $t0 = time;
    my ($none, $why) = fifo_guard(sub { load_template_hashes($root) });
    ok(!ref $none, 'a manifest symlinked to a FIFO: refused');
    cmp_ok(time - $t0, '<', 3, '...promptly');

    unlink $m;
    write_file($m, ' ' x (1024 * 1024 + 1));
    ($none, $why) = load_template_hashes($root);
    ok(!defined $none, 'a manifest over 1 MiB: refused');
    like($why, qr/larger than/, '...saying so');
};

subtest 'copy_sha256' => sub {
    my $root = tree();
    my ($sha) = copy_sha256("$root/.githooks/post-checkout");
    is($sha, $HASHES{ STUB_TEMPLATE() }, 'hashes a regular file');
    my (undef, $why) = copy_sha256("$root/nowhere");
    like($why, qr/absent|No such file/, 'names why it could not');
};

done_testing();
