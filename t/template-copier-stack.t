#!/usr/bin/env perl
#
# template-copier-stack.t - Task 283.2, TC-B1/B2 (FR2): creation follows the
# task stack rule, and a refused create writes nothing.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use Cwd qw(abs_path);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo create_task_chain isolate_git write_file
                         read_file run_cmd);

CWFTest::Fixtures::tap_utf8();

my $LIVE = abs_path("$FindBin::Bin/..");
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my $repo = create_git_repo(tempdir(CLEANUP => 1)) or plan skip_all => 'git unavailable';
system('cp', '-a', "$LIVE/.cwf", "$repo/.cwf") == 0 or die "cp .cwf: $?";
system('chmod', '-R', 'u+w', "$repo/.cwf") == 0 or die "chmod: $?";
unlink "$repo/.cwf/task-stack", "$repo/.cwf/task-stack.lock";
my $ig = "$repo/implementation-guide";
File::Path::make_path($ig);
system('cp', "$LIVE/implementation-guide/cwf-project.json", "$ig/cwf-project.json") == 0
    or die "cp config: $?";
# Parents at the pool's version: a subtask is refused under any other (Task 302.6).
require CWF::WorkflowFiles;
$CWFTest::Fixtures::CHAIN_VERSION = CWF::WorkflowFiles::pool_version();
# The planning closed and the child ended, so that no subtask here is out of
# order (Task 344; t/planned-subtasks.t tests that check).
create_task_chain($ig, '7-chore-parent', ['7.1-chore-child', 'Finished']);
CWFTest::Fixtures::close_planning("$ig/7-chore-parent");
create_task_chain($ig, '8-chore-other');

sub stack  { write_file("$repo/.cwf/task-stack", join '', map { "$_\n" } @_) }
# One slug per task-num: creation refuses a slug another task already uses
# (Task 295), and these cases are about the stack rule, not identifiers.
sub create {
    my ($num) = @_;
    my $tag = $num =~ tr/./-/r;
    return run_cmd({ chdir => $repo }, "$repo/.cwf/scripts/command-helpers/template-copier-v2.1",
                   '--task-type=chore', "--task-num=$num", "--description=made here $tag");
}
sub made { my @d = glob("$ig/$_[0]"); return scalar @d }

subtest 'B1: a top-level task needs an empty stack' => sub {
    stack();
    my ($rc, undef, $err) = create('9');
    is($rc, 0, 'onto an empty stack: created') or diag $err;
    ok(made('9-chore-made-here-9'), '...on disk');

    stack('8-chore-other');
    ($rc, undef, $err) = create('10');
    is($rc, 4, 'onto a non-empty stack: refused');
    like($err, qr/top-level task starts on an empty stack.*8-chore-other/, '...saying why');
    ok(!made('10-*'), '...and nothing is created');
};

subtest 'B2: a subtask needs its parent on top' => sub {
    stack('7-chore-parent');
    my ($rc, undef, $err) = create('7.2');
    is($rc, 0, 'a subtask of the top: created') or diag $err;
    ok(made('7-chore-parent/7.2-chore-made-here-7-2'), '...on disk');

    stack('8-chore-other');
    ($rc, undef, $err) = create('7.3');
    is($rc, 4, 'a subtask of a task that is not the top: refused');
    ok(!made('7-chore-parent/7.3-*'), '...nothing created');

    stack('7-chore-parent');
    ($rc, undef, $err) = create('7.1.1');
    is($rc, 4, 'a grandchild without its child on top: refused');
    like($err, qr/parent task 7\.1 is not the top/, '...saying why');
    ok(!made('7-chore-parent/7.1-chore-child/7.1.1-*'), '...nothing created');
};

subtest 'a corrupt stack refuses creation' => sub {
    stack('7.1-chore-child');
    my ($rc, undef, $err) = create('7.3');
    is($rc, 4, 'refused');
    like($err, qr/corrupt at line 1/, '...naming the line');
};

done_testing();
