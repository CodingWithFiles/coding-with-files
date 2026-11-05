#!/usr/bin/env perl
#
# common-read-free-text-file.t - CWF::Common::read_free_text_file (Task 299)
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use File::Temp ();
use Cwd ();
use POSIX ();

use lib "$FindBin::Bin/lib";
use CWF::Common qw(read_free_text_file scratch_parent $LINE_BREAKING);
use CWFTest::Fixtures qw($FREE_TEXT_PROBE);
CWFTest::Fixtures::tap_utf8();

my $PROBE = $FREE_TEXT_PROBE;

my $tmp = File::Temp->newdir(CLEANUP => 1);
my $repo = "$tmp/repo";
mkdir $repo or die "mkdir $repo: $!";
my $orig = Cwd::getcwd();
chdir $repo or die "chdir: $!";
system('git', 'init', '-q') == 0 or die 'git init failed';

local $CWF::Common::SCRATCH_BASE = "$tmp/base";
mkdir "$tmp/base", 0700 or die $!;
my ($parent) = scratch_parent();
mkdir $parent, 0700 or die "mkdir $parent: $!";
my $leaf = "$parent/task-1";
mkdir $leaf, 0700 or die $!;

sub put {
    my ($path, $text, $raw) = @_;
    # $raw: the bytes are the subject (not UTF-8).
    $raw ? CWFTest::Fixtures::write_file_bytes($path, $text) : CWFTest::Fixtures::write_file($path, $text);
    return $path;
}

sub refused {
    my ($path, $re, $name, %opt) = @_;
    my $ok = eval { read_free_text_file($path, flag => '--x-file', %opt); 1 };
    ok(!$ok, "$name: refused");
    like($@, $re, "$name: message");
    like($@, qr/\A--x-file: /, "$name: names the flag");
}

subtest 'TC-R1 multi-line success, literal' => sub {
    my $p = put("$leaf/body.txt", $PROBE);
    is(read_free_text_file($p, flag => '--body-file'), substr($PROBE, 0, -1),
       'probe returned verbatim less one trailing newline');
};

subtest 'TC-R2 a file holding 0' => sub {
    my $p = put("$leaf/zero.txt", "0\n");
    is(read_free_text_file($p, single_line => 1), '0', '"0" is a value, not a failure');
};

subtest 'TC-R3 single-line refuses a newline' => sub {
    refused(put("$leaf/two.txt", "a\nb\n"), qr/must be one line/, 'two lines', single_line => 1);
};

subtest 'TC-R4 line-breaking characters' => sub {
    for my $c ("\x1b", "\x{9b}", "\x{2028}", "\0") {
        my $name = sprintf 'U+%04X', ord $c;
        my $p = put("$leaf/c.txt", "a${c}b\n");
        refused($p, qr/one line|control characters/, "$name single", single_line => 1);
        refused($p, qr/control characters/, "$name multi");
    }
    my $p = put("$leaf/tab.txt", "a\tb\nc\n");
    is(read_free_text_file($p), "a\tb\nc", 'multi-line keeps tab and newline');
    ok("\x{2029}" =~ $LINE_BREAKING, '$LINE_BREAKING exported and covers Zp');
};

subtest 'TC-R5 empty and whitespace-only' => sub {
    refused(put("$leaf/e.txt", ''), qr/empty/, 'empty');
    refused(put("$leaf/w.txt", "  \n"), qr/empty/, 'whitespace-only');
};

subtest 'TC-R6 missing file' => sub {
    refused("$leaf/nope.txt", qr/no such file \(did the Write land\?\)/, 'missing');
};

subtest 'TC-R7 outside scratch' => sub {
    refused(put("$repo/in-repo.txt", "x\n"), qr/not under the CwF scratch directory/, 'repo file');
    mkdir "$tmp/other";
    refused(put("$tmp/other/f.txt", "x\n"), qr/not under the CwF scratch directory/, 'other dir');
};

subtest 'TC-R8 symlinks' => sub {
    put("$tmp/other/target.txt", "x\n");
    symlink "$tmp/other/target.txt", "$leaf/link.txt" or die $!;
    refused("$leaf/link.txt", qr/not under|unreadable/, 'leaf symlink out');
    put("$leaf/real.txt", "x\n");
    symlink "$leaf/real.txt", "$leaf/inlink.txt" or die $!;
    refused("$leaf/inlink.txt", qr/symlink/, 'leaf symlink inside scratch (O_NOFOLLOW)');
    mkdir "$tmp/other/d";
    put("$tmp/other/d/f.txt", "x\n");
    symlink "$tmp/other/d", "$leaf/dirlink" or die $!;
    refused("$leaf/dirlink/f.txt", qr/not under the CwF scratch directory/, 'symlinked directory out');
};

subtest 'TC-R9 symlinked level' => sub {
    local $CWF::Common::SCRATCH_BASE = "$tmp/baselink";
    symlink "$tmp/base", "$tmp/baselink" or die $!;
    refused("$leaf/real.txt", qr/symlink/, 'symlinked base');
};

subtest 'TC-R10 writable level' => sub {
    chmod 0777, $parent or die $!;
    refused(put("$leaf/ok.txt", "x\n"), qr/scratch level .*chmod go-w/, 'group/other-writable parent');
    chmod 0700, $parent or die $!;
};

subtest 'TC-R11 umask 022 levels accepted' => sub {
    chmod 0755, "$tmp/base", $parent or die $!;
    is(read_free_text_file(put("$leaf/ok.txt", "x\n")), 'x', '0755 levels owned by us are fine');
    chmod 0700, "$tmp/base", $parent or die $!;
};

subtest 'TC-R12 non-regular' => sub {
    POSIX::mkfifo("$leaf/fifo", 0600) or die "mkfifo: $!";
    local $SIG{ALRM} = sub { die "hung\n" };
    alarm 5;
    refused("$leaf/fifo", qr/not a regular file/, 'fifo');
    mkdir "$leaf/dir";
    refused("$leaf/dir", qr/not a regular file/, 'directory');
    alarm 0;
};

subtest 'TC-R13 oversize' => sub {
    refused(put("$leaf/big.txt", 'x' x 65537), qr/too large/, '65537 octets');
};

subtest 'TC-R14 invalid UTF-8' => sub {
    refused(put("$leaf/bad.txt", "\xff\n", 1), qr/not valid UTF-8/, '\xff');
};

subtest 'TC-R15 only directly in a task leaf' => sub {
    refused(put("$parent/review-capture-record-changeset", "run=x\n"),
            qr/directly in a task-<num> directory/, 'a file in the scratch parent itself');
    mkdir "$leaf/sub" or die "mkdir: $!";
    refused(put("$leaf/sub/f.txt", "x\n"), qr/directly in a task-<num> directory/, 'a nested file');
    mkdir "$parent/notes" or die "mkdir: $!";
    refused(put("$parent/notes/f.txt", "x\n"), qr/directly in a task-<num> directory/, 'a non-task directory');
    mkdir "$parent/task-2.1" or die "mkdir: $!";
    is(read_free_text_file(put("$parent/task-2.1/f.txt", "x\n")), 'x', 'a subtask leaf is fine');
    chmod 0777, $leaf or die $!;
    refused(put("$leaf/ok.txt", "x\n"), qr/scratch level .*chmod go-w/, 'a group/other-writable leaf');
    chmod 0700, $leaf or die $!;
};

subtest 'free_text_refusal_is_content classifies by reason, never by path' => sub {
    my $content = sub {
        my ($p, %o) = @_;
        eval { read_free_text_file($p, flag => '--x-file', %o); 1 } and return 'accepted';
        return CWF::Common::free_text_refusal_is_content($@) ? 'content' : 'location';
    };
    is($content->(put("$leaf/a.txt", "a\nb\n"), single_line => 1), 'content', 'one line');
    is($content->(put("$leaf/b.txt", "a\x1bb\n")), 'content', 'control characters');
    is($content->(put("$leaf/c.txt", "\xff\n", 1)), 'content', 'UTF-8');
    is($content->(put("$leaf/d.txt", " \n")), 'content', 'empty');
    is($content->(put("$leaf/e.txt", 'x' x 65537)), 'content', 'too large');
    is($content->("$leaf/must be one line.txt"), 'location', 'a missing file named after a reason');
    is($content->("$tmp/other/empty"), 'location', 'outside scratch');
};

subtest 'absent scratch' => sub {
    local $CWF::Common::SCRATCH_BASE = "$tmp/nobase";
    refused("$leaf/ok.txt", qr/does not exist/, 'no scratch base');
};

chdir $orig or die "chdir: $!";   # before File::Temp removes $tmp
done_testing();
