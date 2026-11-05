#!/usr/bin/env perl
#
# unreadable-error.t - the unreadable-directory error (Task 290)
#
# TC-1 and TC-2 pin what an operator sees, and were green before the error became
# a type: they must not be edited to make a later change pass.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use Scalar::Util ();
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";

use CWFTest::Fixtures qw(mode_guard permissions_enforced write_file run_cmd);
use CWF::TaskPath ();

CWFTest::Fixtures::tap_utf8();

my $REPO = "$FindBin::Bin/..";

subtest 'TC-1: an uncaught raise: exact stderr, errno exit code' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $dir = "$tmp/locked";
    make_path($dir);
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($dir);
    my $script = "$tmp/call";
    write_file($script, "use lib '$REPO/.cwf/lib';\nuse CWF::TaskPath ();\n"
                      . "CWF::TaskPath::list_task_dirs(\$ARGV[0]);\n");
    my $g = mode_guard($dir);
    chmod 0000, $dir or die "chmod: $!";
    my ($rc, $out, $err) = run_cmd({}, $^X, $script, $dir);
    is($err, "[CWF] TaskPath: unreadable directory: cannot read $dir: Permission denied"
           . " at $script line 3.\n", 'stderr');
    is($rc, 13, 'exit status is the errno (EACCES)');
};

subtest 'TC-2: a re-wording caller: exact stderr and exit code' => sub {
    my $tmp = tempdir(CLEANUP => 1);
    my $root = "$tmp/ig";
    make_path($root);
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($root);
    my $g = mode_guard($root);
    chmod 0000, $root or die "chmod: $!";
    my ($rc, $out, $err) = run_cmd({ chdir => $tmp },
        "$REPO/.cwf/scripts/migrations/record-phase-sets", "--base-dir=$root");
    is($err, "record-phase-sets: cannot read the task root (cannot read $root: Permission denied)\n",
       'stderr');
    is($rc, 1, 'exit status is EX_USAGE');
};

sub raised { my @a = @_; eval { CWF::TaskPath::unreadable(@a) }; return $@ }

subtest 'TC-3: is_unreadable goes by type and never dies' => sub {
    my $broken = CWF::TaskPath::BrokenTree->new([]);
    ok(!CWF::TaskPath::is_unreadable($_), 'false: ' . (ref($_) || $_ // 'undef'))
        for "[CWF] TaskPath: unreadable directory: x\n", {}, [], undef, $broken;
    ok(CWF::TaskPath::is_unreadable(raised('d')), 'true: an Unreadable');
};

subtest 'TC-4: trap_unreadable returns the detail, rethrows anything else unchanged' => sub {
    is(CWF::TaskPath::trap_unreadable(raised('cannot read /x')), 'cannot read /x', 'the detail');
    my $text = "[CWF] TaskPath: unreadable directory: x\n";
    eval { CWF::TaskPath::trap_unreadable($text) };
    is($@, $text, 'a plain die, even one holding the prefix text: the same string');
    my $broken = CWF::TaskPath::BrokenTree->new([]);
    eval { CWF::TaskPath::trap_unreadable($broken) };
    is(Scalar::Util::refaddr($@), Scalar::Util::refaddr($broken), 'a BrokenTree: the same object');
};

subtest 'TC-6: no raw control byte on any way out' => sub {
    my $err = raised("cannot read /a\e/b\nc");
    unlike($err->detail, qr/[\x00-\x1f\x7f]/, 'detail');
    unlike("$err" =~ s/\n\z//r, qr/[\x00-\x1f\x7f]/, 'stringified');
};

subtest 'TC-7: the location suffix is present or absent per raise site' => sub {
    is(raised('d', '') . '', "[CWF] TaskPath: unreadable directory: d\n", "'' gives none");
    my $file = __FILE__;
    like(raised('d') . '', qr/: d at \Q$file\E line \d+\.\n\z/, "the default gives the caller's");
};

done_testing();
