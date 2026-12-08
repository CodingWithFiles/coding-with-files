#!/usr/bin/env perl
#
# io-flock.t — CWF::IO::with_flock, the one lock primitive (Task 318, D5).
#
# Contention is driven by a forked holder that signals through a pipe once it
# holds the lock, so no assertion rests on a sleep guessing at scheduling.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use POSIX ();
use Time::HiRes ();
use lib File::Spec->rel2abs("$FindBin::Bin/../.cwf/lib");
use lib File::Spec->rel2abs("$FindBin::Bin/lib");
use CWFTest::Fixtures qw(tap_utf8);

use CWF::IO qw(with_flock);

tap_utf8();

$CWF::IO::FLOCK_POLL = 0.01;
my $tmp = tempdir(CLEANUP => 1);

# hold($path, $mode, $seconds) -> $pid, returning once the child holds it.
sub hold {
    my ($path, $mode, $secs) = @_;
    return CWFTest::Fixtures::held_by_child(sub {
        my ($held) = @_;
        with_flock($path, $mode, undef, sub { $held->(); Time::HiRes::sleep($secs) });
    });
}

sub reap { kill 'TERM', $_[0]; waitpid $_[0], 0 }

subtest 'shared coexists with shared; exclusive times out' => sub {
    my $p = "$tmp/a.lock";
    my $pid = hold($p, 'sh', 5);
    my $ran = 0;
    is_deeply([ with_flock($p, 'sh', 0.3, sub { $ran = 1 }) ], ['locked'], 'sh beside sh');
    ok($ran, 'code ran');
    $ran = 0;
    my $t0 = Time::HiRes::time();
    is_deeply([ with_flock($p, 'ex', 0.2, sub { $ran = 1 }) ], ['timeout'], 'ex under sh');
    ok(!$ran, 'code did not run');
    cmp_ok(Time::HiRes::time() - $t0, '<', 2, 'returned near its bound');
    reap($pid);
};

subtest 'bound undef blocks until the holder releases' => sub {
    my $p = "$tmp/b.lock";
    my $pid = hold($p, 'ex', 0.4);
    my $ran = 0;
    is_deeply([ with_flock($p, 'ex', undef, sub { $ran = 1 }) ], ['locked'], 'locked after the wait');
    ok($ran, 'code ran');
    waitpid $pid, 0;
};

subtest 'an unusable lock path is unlockable, without hanging' => sub {
    symlink("$tmp/target", "$tmp/link.lock") or die;
    is_deeply([ with_flock("$tmp/link.lock", 'ex', 0.2, sub {}) ], ['unlockable', 'symlink'], 'symlink');
    ok(!-e "$tmp/target", 'link target not created');
    POSIX::mkfifo("$tmp/fifo.lock", 0600) or die;
    is_deeply([ with_flock("$tmp/fifo.lock", 'ex', 0.2, sub {}) ], ['unlockable', 'not-regular'], 'FIFO');
    mkdir "$tmp/dir.lock" or die;
    is_deeply([ with_flock("$tmp/dir.lock", 'ex', 0.2, sub {}) ], ['unlockable', 'not-regular'], 'directory');
};

subtest 'not re-entrant: a nested call dies' => sub {
    my $p = "$tmp/c.lock";
    for my $modes ([qw(sh ex)], [qw(ex ex)], [qw(sh sh)]) {
        my ($outer, $inner) = @$modes;
        eval { with_flock($p, $outer, undef, sub { with_flock($p, $inner, 0.1, sub {}) }) };
        like($@, qr/nested call/, "$outer then $inner dies");
    }
    is_deeply([ with_flock($p, 'ex', 0.1, sub {}) ], ['locked'], 'the held entry was cleared');
};

subtest 'code dying releases the lock and the held entry' => sub {
    my $p = "$tmp/d.lock";
    eval { with_flock($p, 'ex', undef, sub { die "boom\n" }) };
    is($@, "boom\n", 'the die propagates');
    my $pid = fork // die;
    if ($pid == 0) {
        my ($r) = with_flock($p, 'ex', 0.2, sub {});
        POSIX::_exit($r eq 'locked' ? 0 : 1);
    }
    waitpid $pid, 0;
    is($? >> 8, 0, 'another process then takes the lock');
    my $holder = hold($p, 'ex', 5);
    is_deeply([ with_flock($p, 'ex', 0.1, sub {}) ], ['timeout'], 'and contention on a fresh hold is seen');
    reap($holder);
};

subtest 'review_lock: a failed lock call never replaces the lock file' => sub {
    require CWF::Common;
    my $p = "$tmp/f.lock";
    with_flock($p, 'ex', 0.1, sub {});
    my $ino = (stat $p)[1];
    my @log;
    no warnings 'redefine';
    local *CWF::IO::with_flock = sub { ('unlockable', 'lock-failed: No locks available') };
    my ($got, $why) = CWF::Common::review_lock($p, 'ex', 0.1, sub {}, sub { push @log, @_ });
    is($got, 'unusable', 'unusable');
    like($why, qr/lock on .* failed/, '...naming the failed lock');
    is((stat $p)[1], $ino, 'the lock file is the same inode');
    unlike("@log", qr/replaced/, 'nothing replaced');
    local *CWF::IO::with_flock = sub { ('unlockable', 'open-failed: Too many open files') };
    ($got) = CWF::Common::review_lock($p, 'ex', 0.1, sub {}, sub { push @log, @_ });
    is($got, 'unusable', 'a failed open: unusable');
    is((stat $p)[1], $ino, '...and the lock file is still the same inode');
};

subtest 'caller faults croak' => sub {
    eval { with_flock("$tmp/e.lock", 'rw', undef, sub {}) };
    like($@, qr/mode must be/, 'bad mode');
    eval { with_flock("$tmp/e.lock", 'ex', undef, 'x') };
    like($@, qr/not a CODE ref/, 'bad code');
};

done_testing();
