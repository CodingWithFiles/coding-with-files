#!/usr/bin/env perl
#
# dirwalk.t — unit tests for CWF::DirWalk (Task 281): run code inside a
# directory reached from an anchor through real directories only.
#
# Isolation: every case works under a throwaway tempdir.
#
use strict;
use warnings;
use utf8;

use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use Cwd qw(cwd);

# The cwd restore is a chdir to a held DIRHANDLE, and no filesystem trick makes
# that fail portably. So chdir is overridden before CWF::DirWalk compiles: with
# $FAIL_RESTORE set, a chdir to a handle fails; every other chdir is real.
our $FAIL_RESTORE;
BEGIN {
    *CORE::GLOBAL::chdir = sub {
        if ($FAIL_RESTORE && ref $_[0]) { require POSIX; $! = POSIX::EACCES(); return 0 }
        return CORE::chdir($_[0]);
    };
}
use CWF::DirWalk qw(in_dir);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(tap_utf8 write_file);
tap_utf8();

my $ORIG = cwd();
my $pwd  = sub { cwd() };

subtest 'walks real directories, runs the code there, and restores the cwd' => sub {
    my $t = tempdir(CLEANUP => 1);
    make_path("$t/a/b");
    my ($ok, @r) = in_dir($t, 'a/b', sub { ($pwd->(), 'x') });
    is($ok, 1, 'success');
    is_deeply(\@r, [Cwd::abs_path("$t/a/b"), 'x'], "the code ran in a/b and its list came back");
    is(cwd(), $ORIG, 'the cwd is restored');
    ($ok, @r) = in_dir($t, '', sub { $pwd->() });
    is_deeply([$ok, @r], [1, Cwd::abs_path($t)], 'an empty path runs at the anchor');
};

subtest 'a symlink anywhere on the path is refused before the code runs' => sub {
    my $t = tempdir(CLEANUP => 1);
    make_path("$t/a", "$t/outside/b");
    symlink "$t/outside", "$t/a/link" or die $!;
    my $ran = 0;
    my ($ok, $why) = in_dir($t, 'a/link/b', sub { $ran++ });
    is($ok, 0, 'refused');
    like($why, qr/link .* symlink/, 'naming the component');
    is($ran, 0, 'the code never ran');
    is(cwd(), $ORIG, 'the cwd is restored after a refusal');
    ($ok) = in_dir($t, 'a/link/b', sub { $ran++ }, create => 1);
    is($ok, 0, 'refused even where the tail may be created');
};

subtest 'create makes only the last N levels, and tolerates EEXIST' => sub {
    my $t = tempdir(CLEANUP => 1);
    make_path("$t/a");
    my ($ok, $why) = in_dir($t, 'a/b/c', sub { 1 }, create => 1);
    is($ok, 0, 'a missing level above the created tail is refused');
    like($why, qr/\bb\b.*absent/, 'and named as absent');
    ok(!-e "$t/a/b", 'nothing was created');
    ($ok) = in_dir($t, 'a/b/c', sub { 1 }, create => 2);
    is($ok, 1, 'the last two levels are created');
    is((stat "$t/a/b/c")[2] & 07777, 0700, 'at 0700');
    ($ok) = in_dir($t, 'a/b/c', sub { 1 }, create => 2);
    is($ok, 1, 'existing levels are accepted');
};

subtest 'components that could climb are refused' => sub {
    my $t = tempdir(CLEANUP => 1);
    for my $rel ('../x', 'a/./b', 'a//b', '/a', 'a/') {
        my ($ok) = in_dir($t, $rel, sub { 1 });
        is($ok, 0, "'$rel' refused");
    }
};

subtest 'a file at a level is refused' => sub {
    my $t = tempdir(CLEANUP => 1);
    write_file("$t/f", '');
    my ($ok, $why) = in_dir($t, 'f', sub { 1 });
    is($ok, 0, 'refused');
    like($why, qr/not a directory/, 'as not a directory');
};

subtest 'an exception from the code propagates after the cwd is restored' => sub {
    my $t = tempdir(CLEANUP => 1);
    my $ok = eval { in_dir($t, '', sub { die "boom\n" }); 1 };
    ok(!$ok, 'it died');
    is($@, "boom\n", 'with the code\'s exception');
    is(cwd(), $ORIG, 'and the cwd is restored');
};

subtest 'a failed cwd restore is reported, and never loses the code\'s exception' => sub {
    my $t = tempdir(CLEANUP => 1);
    my @r;
    {
        local $FAIL_RESTORE = 1;
        @r = in_dir($t, '', sub { 'wrote' });
    }
    chdir $ORIG or die $!;
    is($r[0], 0, 'a restore failure after the code ran is not success');
    like($r[1], qr/cannot return to the original directory/, 'and says why');
    ok($r[2], 'and says the code had already run');

    my $ok = eval {
        local $FAIL_RESTORE = 1;
        in_dir($t, '', sub { die "boom\n" });
        1;
    };
    chdir $ORIG or die $!;
    ok(!$ok, 'the code died and the restore failed: it still dies');
    like($@, qr/\Aboom\n.*cannot return/s, 'with the code\'s exception first, then the restore failure');

    my $obj = bless {}, 'Some::Error';
    my @warned;
    $ok = eval {
        local $SIG{__WARN__} = sub { push @warned, @_ };
        local $FAIL_RESTORE = 1;
        in_dir($t, '', sub { die $obj });
        1;
    };
    chdir $ORIG or die $!;
    is($@, $obj, 'an exception OBJECT propagates unchanged, never stringified');
    like("@warned", qr/cannot return/, 'and the restore failure is warned');

    @r = do { local $FAIL_RESTORE = 1; in_dir($t, 'missing', sub { 1 }) };
    chdir $ORIG or die $!;
    ok(!$r[2], 'a refused walk with a failed restore says the code never ran');
};

subtest 'scalar context is the success flag' => sub {
    my $t = tempdir(CLEANUP => 1);
    my $s = in_dir($t, '', sub { (0, 'code result') });
    is($s, 1, 'success reads 1, not the code\'s last value');
    $s = in_dir($t, 'missing', sub { 1 });
    is($s, 0, 'a refusal reads 0, not its reason');
};

done_testing();
