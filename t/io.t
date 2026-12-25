#!/usr/bin/env perl
#
# io.t — CWF::IO, the one owner of file, stream and process I/O (Task 303.1).
#
# The behaviour each function inherits from the helper it replaced is pinned by
# that helper's ported tests; the subtests here are for what the move adds or
# changes: the read reasons, list-context croaks, strict conversion, the stdin
# feed, run_quiet's child setup, display, print_bytes, init_script and
# pod_usage. Isolation: everything under a throwaway tempdir.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use JSON::PP ();
use POSIX ();
use Time::HiRes ();
use lib File::Spec->rel2abs("$FindBin::Bin/../.cwf/lib");
use lib File::Spec->rel2abs("$FindBin::Bin/lib");
# A fixture whose bytes are the subject (not UTF-8, or asserted octets) is
# written with write_file_bytes: this file tests CWF::IO's own decoding.
use CWFTest::Fixtures qw(write_file write_file_bytes read_file must_read_bytes run_cmd run_cmd_bytes
                         tap_utf8 permissions_enforced);

use CWF::IO qw(is_content_fault is_exposed is_not_object each_line read_bytes read_text read_json read_context_block write_bytes
               write_text write_json append_text capture_cmd run_quiet call_in_child
               decode_text encode_text display);
tap_utf8();

my $tmp = tempdir(CLEANUP => 1);
my $PERL = $^X;

# --- reads ---------------------------------------------------------------------

subtest 'read_bytes: each failure has its own reason' => sub {
    write_file("$tmp/f", "abc");
    my ($b, $why, $st) = read_bytes("$tmp/f");
    is($b, 'abc', 'content');
    is(ref $st, 'ARRAY', 'stat in slot 2');
    is((read_bytes("$tmp/missing"))[1], 'absent', 'absent');
    symlink("$tmp/f", "$tmp/link") or die $!;
    is((read_bytes("$tmp/link"))[1], 'symlink', 'a symlink is symlink, never absent');
    symlink("$tmp/nowhere", "$tmp/dangling") or die $!;
    is((read_bytes("$tmp/dangling"))[1], 'symlink', 'a dangling symlink is symlink');
    is((read_bytes("$tmp/link", follow => 1))[0], 'abc', 'follow => 1 reads through it');
    mkdir "$tmp/d";
    is((read_bytes("$tmp/d"))[1], 'not-regular', 'a directory is not-regular');
    POSIX::mkfifo("$tmp/fifo", 0600) or die $!;
    is((read_bytes("$tmp/fifo"))[1], 'not-regular', 'a FIFO is not-regular, and does not hang');
    is((read_bytes("$tmp/f", max => 2))[1], 'oversize', 'oversize');
    write_file("$tmp/noperm", "x");
    chmod 0000, "$tmp/noperm";
    SKIP: {
        skip 'root reads a mode-0 file', 1 unless $> != 0;
        is((read_bytes("$tmp/noperm"))[1], 'unreadable', 'EACCES is unreadable');
    }
    chmod 0600, "$tmp/noperm";
};

subtest 'read_bytes: head => N reads at most N octets of any size of file' => sub {
    write_file("$tmp/h", 'x' x 10_000);
    my ($b) = read_bytes("$tmp/h", head => 4096);
    is(length $b, 4096, 'the first 4096 octets of a larger file');
    is((read_bytes("$tmp/f", head => 4096))[0], 'abc', 'a smaller file whole');
    symlink("$tmp/h", "$tmp/hl") or die $!;
    is((read_bytes("$tmp/hl", head => 4))[1], 'symlink', 'the same refusals');
};

subtest 'is_exposed: another account owns the file, or can write to it (Task 342 TC-1)' => sub {
    my $st = sub { my ($mode, $uid) = @_; my @s = (0) x 13; @s[2, 4] = (0100000 | $mode, $uid); \@s };
    is(is_exposed($st->($_, $>)), 1, sprintf '%04o is exposed', $_)     for 0620, 0602, 0020, 0002;
    is(is_exposed($st->($_, $>)), 0, sprintf '%04o is not exposed', $_) for 0600, 0644, 0400;
    is(is_exposed($st->(0600, $> + 1)), 1, 'another owner is exposed, whatever the mode');
};

subtest 'read_bytes: refuse_exposed (Task 342 TC-2)' => sub {
    my @on = (refuse_exposed => 1);
    write_file("$tmp/exp", 'abc', 0620);
    my ($b, $why, $st, $detail) = read_bytes("$tmp/exp", @on);
    is($why, 'exposed', 'group-writable: exposed');
    ok(!defined $b && !defined $st && defined $detail, 'no content, and a detail');
    is((read_bytes("$tmp/exp", @on, max => 1))[1], 'exposed', 'over the size limit too: exposed');
    is((read_json("$tmp/exp", @on))[1], 'exposed', 'read_json passes it on');
    is((read_bytes("$tmp/exp"))[0], 'abc', 'without the option it is read as before');
    write_file("$tmp/sound", 'abc', 0644);
    is((read_bytes("$tmp/sound", @on))[0], 'abc', '0644 is read');
    symlink("$tmp/sound", "$tmp/explink") or die $!;
    is((read_bytes("$tmp/explink", @on))[1], 'symlink', 'a symlink stays symlink');
    is((read_bytes("$tmp/none", @on))[1], 'absent', 'absent stays absent');
    SKIP: {
        skip 'this account reads a file whatever its mode', 3 unless permissions_enforced($tmp);
        chmod 0020, "$tmp/exp";
        is((read_bytes("$tmp/exp", @on))[1], 'exposed', '0020, which cannot be opened: exposed');
        is((read_bytes("$tmp/exp"))[1], 'unreadable', 'and unreadable without the option');
        chmod 0000, "$tmp/sound";
        is((read_bytes("$tmp/sound", @on))[1], 'unreadable', 'unreadable but not exposed: unreadable');
    }
    chmod 0600, "$tmp/exp", "$tmp/sound";
};

subtest 'each_line: streams byte lines, stops early, a short read fails, same refusals' => sub {
    write_file_bytes("$tmp/lines", "a\n\xe9\nc\n");
    my @seen;
    my ($ok, $why) = each_line("$tmp/lines", sub { push @seen, $_[0]; 1 });
    is($ok, 1, 'read');
    is_deeply(\@seen, ["a\n", "\xe9\n", "c\n"], 'each line as bytes, with its line end');
    @seen = ();
    my @r = each_line("$tmp/lines", sub { push @seen, $_[0]; 0 });
    is_deeply([$r[0], @seen], [1, "a\n"], 'a false return stops the read, and is not short');
    write_file("$tmp/shrink", "a\n" . ('x' x 100_000) . "\n");
    ($ok, $why) = each_line("$tmp/shrink", sub { truncate("$tmp/shrink", 2); 1 });
    is($why, 'unreadable', 'a read ending short of the size at open is unreadable');
    is((each_line("$tmp/link", sub { 1 }))[1], 'symlink', 'a symlink is refused');
    is((each_line("$tmp/missing", sub { 1 }))[1], 'absent', 'absent');
};

subtest 'read_text and read_json: invalid-utf8 and invalid-json' => sub {
    write_file_bytes("$tmp/u", "caf\xc3\xa9");
    is((read_text("$tmp/u"))[0], "caf\x{e9}", 'decoded');
    write_file_bytes("$tmp/bad", "caf\xe9");
    is((read_text("$tmp/bad"))[1], 'invalid-utf8', 'invalid UTF-8');
    write_file_bytes("$tmp/sur", "\xed\xa0\x80");
    is((read_text("$tmp/sur"))[1], 'invalid-utf8', 'a surrogate is refused, not substituted');
    write_file_bytes("$tmp/big", "\xf4\x90\x80\x80");
    is((read_text("$tmp/big"))[1], 'invalid-utf8', 'U+110000 is refused');
    write_file_bytes("$tmp/j", qq({"k":"\\u00e9","b":"\xc3\xa9"}));
    is_deeply((read_json("$tmp/j"))[0], { k => "\x{e9}", b => "\x{e9}" }, 'JSON decoded strictly');
    write_file("$tmp/nj", '{not json');
    is((read_json("$tmp/nj"))[1], 'invalid-json', 'not JSON');
    write_file_bytes("$tmp/bj", "{\"k\":\"\xe9\"}");
    is((read_json("$tmp/bj"))[1], 'invalid-utf8', 'JSON that is not UTF-8 is invalid-utf8');
};

subtest 'read_json: a null or bare-scalar top level is not-container' => sub {
    write_file("$tmp/null", 'null');
    my ($d, $why) = read_json("$tmp/null");
    is($d, undef, 'no data');
    is($why, 'not-container', 'null is not-container, not success');
    write_file("$tmp/scalar", '"x"');
    is((read_json("$tmp/scalar"))[1], 'not-container', 'a bare scalar is not-container');
    ok(is_content_fault($_), "$_ is a content fault") for qw(invalid-utf8 invalid-json not-container);
    ok(!is_content_fault($_), "$_ is not") for qw(absent symlink not-regular oversize unreadable);
    ok(is_not_object([], undef), "an array is not an object");
    ok(is_not_object(undef, "not-container"), "not-container is not an object");
    ok(!is_not_object({}, undef), "a hash is");
    ok(!is_not_object(undef, $_), "$_ is a different failure") for qw(absent invalid-json);
    write_file("$tmp/arr", '[]');
    is_deeply((read_json("$tmp/arr"))[0], [], 'an array is data');
};

subtest 'reads croak outside list context' => sub {
    write_file("$tmp/f", "abc");
    for my $f (\&read_bytes, \&read_text, \&read_json, \&CWF::IO::decode_json_text, \&read_context_block) {
        my $r = eval { my $x = $f->("$tmp/f"); 1 };
        like($@, qr/list context required/, 'scalar call croaks');
    }
};

subtest 'read_context_block: a truncated block reads as not ended' => sub {
    write_file("$tmp/c", "# changeset-context: v1 x\n# cap 1\n");
    my ($lines, $why, $ended, $task) = read_context_block("$tmp/c");
    is_deeply($lines, ['# cap 1'], 'lines');
    is($ended, 0, 'not ended');
    is($task, 'x', 'task');
    write_file("$tmp/c2", "# changeset-context: v1 x\n# cap 1\n# changeset-context: end\nbody\n");
    is((read_context_block("$tmp/c2"))[2], 1, 'ended');
    write_file("$tmp/c3", "# other\n");
    is((read_context_block("$tmp/c3"))[1], 'not-artefact', 'not-artefact');
    symlink("$tmp/c2", "$tmp/cl") or die $!;
    is((read_context_block("$tmp/cl"))[1], 'symlink', 'symlink');
};

# Task 322 TC-14: an artefact written before Task 322, one `# excluded` line
# per path, still reads within the bound and is refused past it.
subtest 'Task 322 TC-14: a pre-322 per-path block' => sub {
    my $old = sub {
        my ($n) = @_;
        return "# changeset-context: v1 x\n# cap 1\n"
             . join('', map { "# excluded a/f$_.txt derived-upstream derived-upstream\n" } 1 .. $n)
             . "# changeset-context: end\nbody\n";
    };
    write_file("$tmp/old-in", $old->(CWF::IO::CONTEXT_MAX_LINES() - 2));
    my ($lines, $why, $ended) = read_context_block("$tmp/old-in");
    is(scalar @{ $lines // [] }, CWF::IO::CONTEXT_MAX_LINES() - 1, 'within the bound: read as before')
        or diag $why;
    is($ended, 1, 'and ended');
    write_file("$tmp/old-over", $old->(CWF::IO::CONTEXT_MAX_LINES()));
    is((read_context_block("$tmp/old-over"))[1], 'oversize', 'past it: refused oversize');
};

# --- conversion ----------------------------------------------------------------

subtest 'decode_text / encode_text are strict and name their source' => sub {
    is(decode_text("\xe2\x80\x94", 'x'), "\x{2014}", 'decode');
    eval { decode_text("\xe9", 'the-src') };
    like($@, qr/the-src: not valid UTF-8/, 'decode failure names the source');
    is(encode_text("\x{2014}", 'x'), "\xe2\x80\x94", 'encode');
    eval { encode_text("\x{d800}", 'lone') };
    like($@, qr/lone: cannot encode as UTF-8/, 'a lone surrogate dies naming its source');
};

subtest 'write_text of a lone surrogate dies naming the path, and writes nothing' => sub {
    eval { write_text("$tmp/sur.txt", "a\x{d800}b", mode => 0600) };
    like($@, qr/sur\.txt: cannot encode as UTF-8/, 'dies naming the path');
    ok(!-e "$tmp/sur.txt", 'nothing written');
};

subtest 'display escapes controls, separators and bidi; keeps other non-ASCII' => sub {
    is(display("caf\xc3\xa9"), "caf\x{e9}", 'bytes decoded');
    is(display("a\e[31mb"), 'a\x{1b}[31mb', 'ESC escaped');
    is(display("x\x{202e}y"), 'x\x{202e}y', 'bidi override escaped');
    is(display("p\x{2028}q"), 'p\x{2028}q', 'line separator escaped');
    is(display("\xff"), "\x{fffd}", 'invalid bytes substituted, not fatal');
    is(display("\x{263a}"), "\x{263a}", 'characters kept');
    is(display(undef), '(undef)', 'undef shown');
    is(display("a\x{061c}b"), 'a\x{61c}b', 'Arabic letter mark escaped');
    # Task 340: what cannot be seen is marked too; accented text stays readable.
    is(display("a\x{200b}b\x{200d}c\x{feff}"), 'a\x{200b}b\x{200d}c\x{feff}', 'zero-width characters escaped');
    is(display("na\x{ef}ve \x{2014} \x{17c}\x{f3}\x{142}w \x{65e5}\x{672c}"), "na\x{ef}ve \x{2014} \x{17c}\x{f3}\x{142}w \x{65e5}\x{672c}",
       'ordinary text kept');
};

subtest '_read_line decodes one line; read_tty_line refuses scalar context and no terminal' => sub {
    open(my $fh, '<', \"yes\r\nno\n\xff\n") or die;
    is(CWF::IO::_read_line($fh, 't'), 'yes', 'line without its end');
    is(CWF::IO::_read_line($fh, 't'), 'no', 'next line');
    is(CWF::IO::_read_line($fh, 't'), "\x{FFFD}", 'invalid UTF-8 is U+FFFD');
    is(CWF::IO::_read_line($fh, 't'), undef, 'EOF is undef');
    ok(!eval { my $x = CWF::IO::read_tty_line('p'); 1 } && $@ =~ /list context/, 'scalar context croaks');
    # No controlling terminal: a new session has none, so /dev/tty cannot
    # open. The real terminal is never opened by this test.
    pipe(my $r, my $w) or die;
    my $pid = fork // die;
    if (!$pid) {
        close $r;
        # Without a new session the real terminal would be opened: stop instead.
        POSIX::setsid() or POSIX::_exit(1);
        eval {
            my ($line, $why, undef, $detail) = CWF::IO::read_tty_line('p');
            print {$w} join('|', $line // 'undef', $why // '', defined $detail ? 'detail' : 'none');
            close $w;
        };
        POSIX::_exit(0);
    }
    close $w;
    my $got = do { local $/; <$r> };
    waitpid $pid, 0;
    is($got, 'undef|no-terminal|detail', 'no controlling terminal is no-terminal, with $!');
};

subtest 'write_json round-trips through read_json; output is UTF-8' => sub {
    write_json("$tmp/o.json", { k => "caf\x{e9} \x{2014}" }, mode => 0600);
    like(must_read_bytes("$tmp/o.json"), qr/caf\xc3\xa9 \xe2\x80\x94/, 'UTF-8 on disk');
    is((read_json("$tmp/o.json"))[0]{k}, "caf\x{e9} \x{2014}", 'round trip');
    is((stat "$tmp/o.json")[2] & 07777, 0600, 'mode');
};

subtest 'append_text: create, refuse a symlink and a non-regular file, never die' => sub {
    is_deeply([append_text("$tmp/log", "a \x{2014}", create => 1)], [1], 'created');
    append_text("$tmp/log", "b\n", create => 1);
    is(must_read_bytes("$tmp/log"), "a \xe2\x80\x94\nb\n", 'encoded lines, one newline each');
    is((stat "$tmp/log")[2] & 07777, 0600, 'created owner-only');
    is((append_text("$tmp/nolog", 'x', create => 0))[1], 'absent', 'absent without create');
    symlink("$tmp/log", "$tmp/loglink") or die $!;
    like((append_text("$tmp/loglink", 'x', create => 1))[1], qr/unwritable/, 'symlink refused');
    is((append_text("$tmp/d", 'x', create => 1))[1] =~ /unwritable|not-regular/ ? 1 : 0, 1,
       'a directory is refused');
    is((append_text("$tmp/log", "\x{d800}", create => 1))[0], 0, 'an unencodable line is refused');
};

# --- processes -----------------------------------------------------------------

subtest 'capture_cmd: stdin => feeds the child, which reads it' => sub {
    my ($out, $code) = capture_cmd({ stdin => "in\xe2\x80\x94" }, $PERL, '-e',
        'binmode STDIN; binmode STDOUT; local $/; print scalar <STDIN>');
    is($out, "in\xe2\x80\x94", 'bytes in, bytes out');
    is($code, 0, 'exit 0');
};

subtest 'capture_cmd: a stdin child exiting unread is not a failure; SIGPIPE restored' => sub {
    local $SIG{PIPE} = 'DEFAULT';
    my ($out, $code) = capture_cmd({ stdin => 'x' x 1_000_000 }, $PERL, '-e', 'exit 0');
    is($code, 0, 'exit status decides, not EPIPE');
    is($SIG{PIPE}, 'DEFAULT', 'SIGPIPE handling restored');
    ($out, $code) = capture_cmd({ stdin => 'x' x 1_000_000 }, $PERL, '-e', 'exit 3');
    is($code, 3, 'a non-zero exit unread is that exit');
};

subtest 'capture_cmd: timeout kills the child and reads as -2 timeout (Task 317)' => sub {
    my ($out, $code, $detail) = capture_cmd({ timeout => 1 }, $PERL, '-e', 'print "x"; sleep 20');
    is($code, -2, 'a child past its limit is -2');
    is($detail, 'timeout', 'with the detail timeout');
    ($out, $code) = capture_cmd({ timeout => 5 }, $PERL, '-e', 'print "ok"');
    is_deeply([$out, $code], ['ok', 0], 'a child within its limit is unaffected');
    ok(!eval { capture_cmd({ timeout => 0 }, $PERL, '-e', '1'); 1 }, 'a zero timeout is a caller error');

    # A caller's own alarm survives, under its own handler, and a sooner one wins.
    my $fired = 0;
    local $SIG{ALRM} = sub { $fired++ };
    alarm 30;
    capture_cmd({ timeout => 5 }, $PERL, '-e', '1');
    my $left = alarm 0;
    ok($left > 20 && $left <= 30, 'the caller\'s alarm is re-armed with what it had left');
    alarm 1;
    ($out, $code, $detail) = capture_cmd({ timeout => 20 }, $PERL, '-e', 'sleep 10');
    is($detail, 'timeout', 'the caller\'s sooner alarm limits the child');
    select undef, undef, undef, 1.5;
    is($fired, 1, 'and the caller\'s handler still fires');
    alarm 0;

    my (undef, undef, undef, $err) =
        capture_cmd({ stderr => 'capture' }, $PERL, '-e', 'print "out"; print STDERR "the cause"');
    is($err, 'the cause', 'stderr => capture returns it as a fourth value');
    ok(!eval { my $x = capture_cmd({ stderr => 'capture' }, $PERL, '-e', '1'); 1 },
       'stderr => capture in scalar context is a caller error');
    my $mine = sub { 1 };
    local $SIG{ALRM} = $mine;
    capture_cmd({ timeout => 5 }, $PERL, '-e', '1');
    is($SIG{ALRM}, $mine, 'the caller\'s ALRM handler is back after a timed run');
};

subtest 'capture_cmd: a failed exec is exit 127; scalar context dies on a signal' => sub {
    my $out = eval { my $x = capture_cmd({}, "$tmp/no-such-program"); $x };
    is($out, '', 'a failed exec is exit 127, not a spawn failure: output empty');
    eval { my $x = capture_cmd({}, $PERL, '-e', 'kill TERM => $$'); 1 };
    like($@, qr/did not exit normally/, 'a signalled child dies in scalar context');
    my (undef, $code, $sig) = capture_cmd({}, $PERL, '-e', 'kill TERM => $$');
    is($code, -2, 'list context: -2');
    is($sig, POSIX::SIGTERM(), 'and the signal');
};

subtest 'capture_cmd: stdin must be bytes' => sub {
    eval { capture_cmd({ stdin => "\x{2014}" }, $PERL, '-e', '1') };
    like($@, qr/stdin is not bytes/, 'characters croak');
};

# True once no process $pid is left (killed, and reaped by whoever inherits it).
sub gone {
    my ($pid) = @_;
    for (1 .. 40) { return 1 unless kill 0, $pid; Time::HiRes::sleep(0.05) }
    return 0;
}

subtest 'call_in_child: answers, failures and the limit (Task 342 TC-3)' => sub {
    my $timed = sub {
        my $t0 = Time::HiRes::time();
        my @r = call_in_child(@_);
        return (Time::HiRes::time() - $t0, @r);
    };
    my $big = join '', map { chr($_ % 256) } 1 .. 1_000_000;
    ok((call_in_child(sub { $big }, 10))[0] eq $big, '1 MB comes back whole');
    is_deeply([call_in_child(sub { '' }, 5)], [''], 'an empty answer is an answer');

    my %fails = (
        'dies'            => sub { die "no\n" },
        'exits'           => sub { POSIX::_exit(0) },
        'kills itself'    => sub { kill 'KILL', $$; sleep 5 },
        'returns undef'   => sub { undef },
        'returns no bytes' => sub { "\x{2014}" },
    );
    for my $name (sort keys %fails) {
        my ($took, @r) = $timed->($fails{$name}, 2);
        is_deeply(\@r, [undef, 'no-answer'], "code that $name: no-answer");
        cmp_ok($took, '<', 1, '... at once');
    }

    # 60 groups, each calling the next twice: perl measures the pattern by walking every call.
    my $slow_to_compile = join('', map { "(?<g$_>(?&g" . ($_ + 1) . ')(?&g' . ($_ + 1) . '))' } 0 .. 59) . '(?<g60>a)';
    my $group = getpgrp;
    my %stuck = (
        loops => sub { 1 while 1 },
        'compiles a slow pattern' => sub { qr{$slow_to_compile}; 'compiled' },
        'ignores the alarm' => sub { local $SIG{ALRM} = 'IGNORE'; 1 while 1 },
        # It ends by itself after 3 s, so that a missing kill fails the bound and does not hang.
        'left its group' => sub {
            local $SIG{ALRM} = 'IGNORE';
            POSIX::setpgid(0, $group) or die "setpgid: $!";
            my $end = time + 3;
            1 while time < $end;
        },
    );
    for my $name (sort keys %stuck) {
        my ($took, @r) = $timed->($stuck{$name}, 0.5);
        is_deeply(\@r, [undef, 'timeout'], "code that $name: timeout");
        ok($took >= 0.45 && $took < 2, "... near its limit ($took)");
    }

    for my $then (['an answer', sub { 'ok' }], ['a timeout', sub { 1 while 1 }]) {
        my ($what, $end) = @$then;
        my $f = "$tmp/started-pid";
        unlink $f;
        my @r = call_in_child(sub {
            if ((fork // die "fork: $!") == 0) {
                write_file("$f.new", $$);
                rename "$f.new", $f or die $!;
                exec {$PERL} $PERL, '-e', 'sleep 60';
            }
            Time::HiRes::sleep(0.02) until -e $f;
            $end->();
        }, 2);
        my $pid = read_file($f);
        ok($pid && gone($pid), "a program the code started is gone after $what");
    }

    is_deeply([call_in_child(sub { my $p = fork; $p ? 'parent' : do { Time::HiRes::sleep(0.2); 'copy' } }, 5)],
              ['parent'], 'code that forks: its own answer comes back');
    is_deeply([call_in_child(sub { my $p = fork; $p ? do { Time::HiRes::sleep(0.3); 'parent' } : 'copy' }, 5)],
              ['parent'], '... and never that of the copy');

    my ($code, $out, $err) = run_cmd({}, $PERL, "-I$FindBin::Bin/../.cwf/lib", '-MCWF::IO=call_in_child', '-e',
        'print "before "; my ($a) = call_in_child(sub { print "X"; print STDERR "X"; system "echo X"; "ok" }, 5); print $a');
    is_deeply([$code, $out, $err], [0, 'before ok', ''], 'what the code prints goes nowhere');

    local $ENV{GIT_CONFIG_COUNT} = 1;
    is((call_in_child(sub { exists $ENV{GIT_CONFIG_COUNT} ? 'kept' : 'gone' }, 5))[0], 'gone',
       'the environment is scrubbed as for any other child');

    for my $name (qw(fork pipe)) {
        ($code, $out, $err) = run_cmd({}, $PERL, "-I$FindBin::Bin/../.cwf/lib", "-I$FindBin::Bin/lib",
            "-MCWFTest::NoChild=$name", '-MCWF::IO=call_in_child', '-e',
            'my @r = call_in_child(sub { "ok" }, 5); print defined $r[0] ? "answer" : $r[1]');
        is_deeply([$out, $err], ['not-started', ''], "$name fails: not-started, and nothing dies");
    }
    ok(!eval { my $x = call_in_child(sub { 'ok' }, 5); 1 }, 'scalar context croaks');
};

subtest 'run_quiet: scrub, /dev/null stdin, signal never reads as 0' => sub {
    local $ENV{GIT_CONFIG_PARAMETERS} = "'x.y=z'";
    local $ENV{GIT_CONFIG_KEY_0} = 'x.y';
    my $probe = "$tmp/env-probe";
    my $code = run_quiet($PERL, '-e',
        'exit((defined $ENV{GIT_CONFIG_PARAMETERS} || defined $ENV{GIT_CONFIG_KEY_0}) ? 1 : 0)');
    is($code, 0, 'GIT_CONFIG_PARAMETERS and GIT_CONFIG_KEY_0 do not reach the child');
    $code = run_quiet($PERL, '-e', 'my $l = <STDIN>; exit(defined $l ? 1 : 0)');
    is($code, 0, 'STDIN is /dev/null');
    $code = run_quiet($PERL, '-e', 'kill TERM => $$');
    is($code, -2, 'scalar: a signal-killed child is -2, never 0');
    my ($c, $st) = run_quiet($PERL, '-e', 'kill TERM => $$');
    is($c, -2, 'list: -2');
    ok(POSIX::WIFSIGNALED($st), 'and the raw status says signalled');
    is(scalar run_quiet($PERL, '-e', 'exit 4'), 4, 'an exit code');
};

subtest 'run_quiet: a one-element command never reaches a shell' => sub {
    my $marker = "$tmp/shell-ran";
    my $code = run_quiet("true; touch $marker");
    ok(!-e $marker, 'no shell ran');
    is($code, 127, 'the exec of that name fails');
};

subtest 'read_stdin_line: undef at EOF; an undecodable answer is no choice' => sub {
    my $prog = q{use CWF::IO qw(init_script read_stdin_line print_bytes); init_script();
                 my @r; while (1) { my $l = read_stdin_line(); push @r, defined $l
                 ? sprintf('%vX', $l) : 'EOF'; last unless defined $l } print join(',', @r);};
    # Bytes: the stdin holds a line that is not UTF-8.
    my ($exit, $out) = run_cmd_bytes({ stdin => "k\n\xff\nI\n" }, $PERL,
        '-I' . File::Spec->rel2abs("$FindBin::Bin/../.cwf/lib"), '-e', $prog);
    is($out, '6B,FFFD,49,EOF', 'a line, U+FFFD for the undecodable one, a line, then undef');
};

# --- channels ------------------------------------------------------------------

my $LIB = File::Spec->rel2abs("$FindBin::Bin/../.cwf/lib");

subtest 'init_script: UTF-8 out, @ARGV back to bytes, under each environment' => sub {
    my $prog = q{use CWF::IO qw(init_script print_bytes); init_script();
                 print "\x{2014}|"; print_bytes($ARGV[0]); print "|", length($ARGV[0]);};
    for my $env ([PERL5OPT => '-CDSLA', LC_ALL => 'C.UTF-8'], [PERL5OPT => undef],
                 [LC_ALL => 'C', PERL5OPT => undef]) {
        local %ENV = %ENV;
        my %e = @$env;
        for (keys %e) { defined $e{$_} ? ($ENV{$_} = $e{$_}) : delete $ENV{$_} }
        # Bytes: the assertion is on the exact octets written.
        my ($exit, $out, $err) = run_cmd_bytes({}, $PERL, "-I$LIB", '-e', $prog, "caf\xc3\xa9");
        my $name = join ' ', map { $_ // '(unset)' } @$env;
        is($exit, 0, "exit 0 ($name)") or diag $err;
        is($out, "\xe2\x80\x94|caf\xc3\xa9|5", "encoded once; argv bytes ($name)");
    }
};

subtest 'init_script raises nothing on a non-UTF-8 argument' => sub {
    local %ENV = %ENV;
    $ENV{PERL5OPT} = '-CDSLA';
    $ENV{LC_ALL} = 'C.UTF-8';
    # Bytes: the argument, echoed back, is not UTF-8.
    my ($exit, $out, $err) = run_cmd_bytes({}, $PERL, "-I$LIB", '-e',
        'use CWF::IO qw(init_script print_bytes); init_script(); print_bytes($ARGV[0])', "\xe9\xff");
    is($exit, 0, 'exit 0');
    is($err, '', 'nothing on stderr');
};

subtest 'pod_usage: é and ☺ on STDOUT, STDERR and -output; no perldoc at -verbose 2' => sub {
    my $script = "$tmp/podder";
    write_file($script, <<"EOS", 0700);
#!$PERL
use lib '$LIB';
use CWF::IO qw(init_script pod_usage);
init_script();
my \$m = shift;
if (\$m eq 'out')  { pod_usage(-exitval => 0, -verbose => 1) }
if (\$m eq 'err')  { pod_usage(-exitval => 2, -verbose => 0) }
if (\$m eq 'fh')   { pod_usage(-exitval => 1, -verbose => 0, -output => \\*STDOUT) }
if (\$m eq 'man')  { pod_usage(-exitval => 0, -verbose => 2) }
__END__

=encoding UTF-8

=head1 NAME

podder - caf\x{e9} \x{263a}

=head1 SYNOPSIS

podder caf\x{e9} \x{263a}

=head1 OPTIONS

caf\x{e9} \x{263a}

=cut
EOS
    my $want = "caf\x{e9} \x{263a}";   # decoded once: a double encode reads back as mojibake
    my ($exit, $out, $err) = run_cmd({}, $script, 'out');
    is($exit, 0, 'STDOUT path exits 0');
    like($out, qr/\Q$want\E/, 'STDOUT carries é and ☺ encoded once');
    ($exit, $out, $err) = run_cmd({}, $script, 'err');
    is($exit, 2, 'STDERR path exits 2');
    like($err, qr/\Q$want\E/, 'STDERR carries them encoded once');
    is($out, '', 'nothing on STDOUT');
    ($exit, $out, $err) = run_cmd({}, $script, 'fh');
    like($out, qr/\Q$want\E/, '-output is honoured');
    local %ENV = %ENV;
    my $bin = "$tmp/bin";
    mkdir $bin;
    write_file("$bin/perldoc", "#!/bin/sh\ntouch $tmp/perldoc-ran\n", 0700);
    $ENV{PATH} = "$bin:$ENV{PATH}";
    ($exit, $out, $err) = run_cmd({}, $script, 'man');
    ok(!-e "$tmp/perldoc-ran", 'perldoc not started');
    like($out, qr/NAME/, 'rendered in-process');
};

subtest '318 FR14 item 5: append_text writes one line, CR and LF escaped' => sub {
    my $d = tempdir(CLEANUP => 1);
    my ($ok) = CWF::IO::append_text("$d/log", "a\nforged=1\rb\x{2028}c\x{1b}[2Jd\x{85}e\n", create => 1);
    ok($ok, 'written');
    is(read_file("$d/log"), "a\\nforged=1\\rb\\u2028c\\u001B[2Jd\\u0085e\n",
       'one line: CR, LF, separators and other controls escaped');
    # A JSON line whose string holds a raw U+2028 (JSON::PP passes it) still parses.
    require JSON::PP;
    my $json = JSON::PP->new->canonical->encode({ cmd => "x\x{2028}y\x{7f}" });
    CWF::IO::append_text("$d/j", $json, create => 1);
    my $back = JSON::PP->new->decode(CWF::IO::decode_text(read_file("$d/j"), 'j'));
    is($back->{cmd}, "x\x{2028}y\x{7f}", 'a JSON line stays valid JSON, its value intact');
};

subtest '318 FR14 item 6: write_bytes creates missing levels 0700, whatever the umask' => sub {
    my $d = tempdir(CLEANUP => 1);
    my $old = umask 0;
    CWF::IO::write_bytes("$d/a/b/f", "x", mode => 0600);
    umask $old;
    is(sprintf('%04o', (stat "$d/a")[2] & 07777), '0700', 'the upper level');
    is(sprintf('%04o', (stat "$d/a/b")[2] & 07777), '0700', 'and the lower');
    write_file("$d/file", '');
    ok(!eval { CWF::IO::write_bytes("$d/file/x/f", "x", mode => 0600); 1 }, 'a level that cannot be made dies');
    like($@, qr/cannot mkdir/, 'naming the directory');
};

# --- is_str, is_answered (Task 319) -----------------------------------------
{
    my $d = JSON::PP->new->decode(q({"s":"1","n":1,"a":[],"h":{}}));
    ok(CWF::IO::is_str($d->{s}),  "is_str: a JSON string");
    ok(!CWF::IO::is_str($d->{n}), "is_str: a JSON number is not");
    ok(!CWF::IO::is_str($d->{a}), "is_str: an array is not");
    ok(!CWF::IO::is_str(undef),    "is_str: undef is not");

    my %case = (
        q({"questions":[],"answers":{"Q?":"Waive"}})                     => 1,
        q({"questions":[],"answers":{},"afkTimeoutMs":60000})             => 0,
        q({"questions":[],"answers":{"Q?":"Waive"},"afkTimeoutMs":60000}) => 0,
        q({"questions":[],"answers":{}})                                  => 0,
        q({"questions":[],"answers":["Waive"]})                           => 0,
        q({"questions":[]})                                               => 0,
        q(["answers"])                                                    => 0,
    );
    for my $json (sort keys %case) {
        is(CWF::IO::is_answered(JSON::PP->new->decode($json)) ? 1 : 0, $case{$json},
           "is_answered: $json");
    }
}

done_testing();
