#!/usr/bin/env perl
# The test helpers' IO contract (Task 303.1.4, FR10): text at the edges, bytes
# only through the named variants, and a command runner that leaves no child
# behind whatever dies.
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use POSIX ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWFTest::Fixtures qw(tap_utf8 run_cmd run_cmd_bytes write_file write_file_bytes
                         read_file must_read_bytes text_sink record_sink collect_sink);

tap_utf8();

my $dir  = tempdir(CLEANUP => 1);
my $TEXT = "café — ✓";
my $BAD  = "ok \xff\xfe";

# No child of this process is left: every run_cmd reaped its own.
sub alone {
    my $p = waitpid(-1, POSIX::WNOHANG());
    return $p == -1;
}

subtest 'non-ASCII stdin comes back equal on stdout and stderr' => sub {
    my ($rc, $out, $err) = run_cmd({ stdin => $TEXT },
        $^X, '-e', 'local $/; my $in = <STDIN>; print $in; print STDERR $in');
    is($rc, 0, 'exit 0');
    is($out, $TEXT, 'stdout is the text');
    is($err, $TEXT, 'stderr is the text');
    ok(utf8::is_utf8($out) || $out !~ /[^\x00-\x7f]/, 'stdout is decoded');
    my ($brc, $bout) = run_cmd_bytes({ stdin => "\xc3\xa9" },
        $^X, '-e', 'local $/; print scalar <STDIN>');
    is($bout, "\xc3\xa9", 'run_cmd_bytes passes bytes through');
};

subtest 'merge keeps the order the child wrote' => sub {
    my ($rc, $out, $err) = run_cmd({ stderr => 'merge' },
        $^X, '-e', 'binmode STDOUT; binmode STDERR; syswrite STDOUT, "1\n"; syswrite STDERR, "2\n"; syswrite STDOUT, "3\n"');
    is($out, "1\n2\n3\n", 'one stream, in order');
    is($err, '', 'nothing separate on stderr');
};

subtest 'the environment passes through unchanged' => sub {
    local $ENV{GIT_CONFIG_COUNT} = '1';
    local $ENV{CWFTEST_PROBE}    = CWF::IO::encode_text($TEXT);
    my ($rc, $out) = run_cmd({},
        $^X, '-e', 'binmode STDOUT; print "$ENV{GIT_CONFIG_COUNT}|$ENV{CWFTEST_PROBE}"');
    is($out, "1|$TEXT", 'both variables reach the child');
};

subtest 'invalid UTF-8 dies naming command, stream and status' => sub {
    for my $stream (qw(STDOUT STDERR)) {
        my $ok = eval { run_cmd({}, $^X, '-e', "binmode $stream; print $stream qq(\\xff); exit 3"); 1 };
        ok(!$ok, "$stream: dies");
        like($@, qr/\Q$^X\E/, "$stream: names the command");
        like($@, qr/\b${\ lc $stream}\b/, "$stream: names the stream");
        like($@, qr/\bexit 3\b/, "$stream: names the exit status");
    }
    my ($rc, $out) = run_cmd_bytes({}, $^X, '-e', 'binmode STDOUT; print qq(\xff)');
    is($out, "\xff", 'run_cmd_bytes returns the bytes unchanged');
};

subtest 'sinks fed a byte at a time equal the one-chunk result' => sub {
    my $bytes = CWF::IO::encode_text("a—b\nc✓d\n" . "ü" x 3 . "\nlast");
    my ($one, $each) = ('', '');
    my $s1 = text_sink(\$one, 'one');  $s1->($bytes); $s1->(undef);
    my $s2 = text_sink(\$each, 'each'); $s2->($_) for split //, $bytes; $s2->(undef);
    is($each, $one, 'text_sink: byte-at-a-time equals one chunk');
    is($one, "a—b\nc✓d\nüüü\nlast", 'text_sink decodes');

    my (@r1, @r2);
    my $r1 = record_sink("\n", sub { push @r1, $_[0] }); $r1->($bytes); $r1->(undef);
    my $r2 = record_sink("\n", sub { push @r2, $_[0] }); $r2->($_) for split //, $bytes; $r2->(undef);
    is_deeply(\@r2, \@r1, 'record_sink: byte-at-a-time equals one chunk');
    is_deeply(\@r1, ['a—b', 'c✓d', 'üüü', 'last'], 'records are text, the unterminated last one passed on');

    my @rb;
    my $rbs = record_sink("\0", sub { push @rb, $_[0] }, bytes => 1);
    $rbs->("x\xff\0y"); $rbs->(undef);
    is_deeply(\@rb, ["x\xff", 'y'], 'bytes => 1 keeps bytes');

    my $t = '';
    my $inc = text_sink(\$t, 'probe');
    $inc->("ok \xe2\x80");
    ok(!eval { $inc->(undef); 1 }, 'an incomplete character at end of stream dies');
    like($@, qr/probe/, 'naming the label');
    my $bad = text_sink(\my $t2, 'probe');
    ok(!eval { $bad->("ok \xff\xfe\xfd\xfc"); 1 }, '4 trailing invalid bytes die');
};

subtest 'a custom sink is called and its stream returns undef' => sub {
    my $seen = '';
    my ($rc, $out, $err) = run_cmd({ stdout_sink => collect_sink(\$seen) },
        $^X, '-e', 'print "hi"; print STDERR "e"');
    is($seen, 'hi', 'the sink got the bytes');
    ok(!defined $out, '$out is undef');
    is($err, 'e', 'stderr still collected');
};

subtest 'bad options croak' => sub {
    ok(!eval { run_cmd({ bogus => 1 }, 'true'); 1 }, 'an unknown option croaks');
    like($@, qr/bogus/, 'naming it');
    ok(!eval { run_cmd({ stderr => 'merge', stderr_sink => sub {} }, 'true'); 1 },
       'merge with stderr_sink croaks');
    ok(!eval { record_sink('', sub {}); 1 }, 'record_sink with an empty separator croaks');
    like($@, qr/empty separator/, 'naming why');
};

subtest 'a dying sink leaves no child and reports the status' => sub {
    my $ok = eval {
        run_cmd({ stdout_sink => sub { die "sink refused\n" if defined $_[0] } },
            $^X, '-e', '$| = 1; print "x" x 65536 for 1 .. 64; sleep 30');
        1;
    };
    ok(!$ok, 'dies');
    like($@, qr/sink refused/, 'with the sink\'s error');
    like($@, qr/\b(?:exit|signal)\b/, 'and the status');
    ok(alone(), 'no child left');
};

subtest 'an alarm around a silent child returns promptly and leaves no child' => sub {
    my $t0 = time;
    my $ok = eval {
        local $SIG{ALRM} = sub { die "timeout\n" };
        alarm 2;
        run_cmd({}, $^X, '-e', 'sleep 60');
        alarm 0;
        1;
    };
    alarm 0;
    ok(!$ok, 'dies');
    like($@, qr/timeout/, 'with the handler\'s error');
    cmp_ok(time - $t0, '<', 20, 'promptly');
    ok(alone(), 'no child left');
};

subtest 'have_git: git that could not run dies; only an exit says no git' => sub {
    no warnings 'redefine';
    for my $rc (-1, -2) {
        local *CWF::IO::run_quiet = sub { $rc };
        ok(!eval { CWFTest::Fixtures::have_git(); 1 }, "status $rc dies");
        like($@, qr/could not run \(status \Q$rc\E\)/, "naming status $rc");
    }
    {
        local *CWF::IO::run_quiet = sub { 127 };
        ok(!CWFTest::Fixtures::have_git(), 'a non-zero exit is no git');
    }
    {
        local *CWF::IO::run_quiet = sub { 0 };
        ok(CWFTest::Fixtures::have_git(), 'exit 0 is git');
    }
};

subtest 'an alarm while waiting on a child that closed its streams leaves no child' => sub {
    my $ok = eval {
        local $SIG{ALRM} = sub { die "timeout\n" };
        alarm 2;
        run_cmd({}, $^X, '-e', 'close STDOUT; close STDERR; sleep 60');
        alarm 0;
        1;
    };
    alarm 0;
    ok(!$ok, 'dies');
    like($@, qr/timeout/, 'with the handler\'s error');
    ok(alone(), 'no child left');
};

subtest 'one string holding ; runs no shell' => sub {
    my ($rc) = run_cmd({}, "true; touch $dir/x");
    is($rc, 127, 'exec fails: exit 127');
    ok(!-e "$dir/x", 'nothing ran');
};

subtest 'chdir to a missing directory fails in the child only' => sub {
    my ($rc) = run_cmd({ chdir => "$dir/missing" }, 'true');
    isnt($rc, 0, 'non-zero exit');
    ok(alone(), 'the child is gone; this process carried on');
};

subtest 'write_file and read_file speak text' => sub {
    my $p = "$dir/t.txt";
    write_file($p, $TEXT);
    is(read_file($p), $TEXT, 'text round trip');
    is(must_read_bytes($p), CWF::IO::encode_text($TEXT), 'stored as UTF-8');
    write_file_bytes("$dir/b", $BAD);
    is(must_read_bytes("$dir/b"), $BAD, 'write_file_bytes stores bytes unchanged');
    ok(!eval { read_file("$dir/b"); 1 }, 'read_file dies on invalid UTF-8');
    like($@, qr{\Q$dir/b\E}, 'naming the path');
    is(read_file("$dir/absent"), undef, 'an absent file is undef');
};

done_testing;
