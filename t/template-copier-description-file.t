#!/usr/bin/env perl
#
# template-copier-description-file.t - Task 299: --description-file reaches the
# wf files verbatim, is exclusive with --description, and is one-shot.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path ();
use FindBin;
use Cwd qw(abs_path);
use Encode qw(encode decode);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo isolate_git write_file read_file run_cmd
                         scratch_leaf $FREE_TEXT_PROBE);

my $LIVE = abs_path("$FindBin::Bin/..");
local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

my ($LINE) = split /\n/, $FREE_TEXT_PROBE;

# A fresh repo with its own scratch leaf, created as the templates prescribe.
sub fixture {
    my $repo = abs_path(create_git_repo(tempdir(CLEANUP => 1)) // plan(skip_all => 'git unavailable'));
    system('cp', '-a', "$LIVE/.cwf", "$repo/.cwf") == 0 or die "cp .cwf: $?";
    system('chmod', '-R', 'u+w', "$repo/.cwf") == 0 or die "chmod: $?";
    unlink "$repo/.cwf/task-stack", "$repo/.cwf/task-stack.lock";
    File::Path::make_path("$repo/implementation-guide");
    system('cp', "$LIVE/implementation-guide/cwf-project.json",
           "$repo/implementation-guide/cwf-project.json") == 0 or die "cp config: $?";
    return ($repo, scratch_leaf($repo));
}

sub create {
    my ($repo, @args) = @_;
    return run_cmd({ cwd => $repo }, "$repo/.cwf/scripts/command-helpers/task-workflow",
                   'create', '--task-type=bugfix', '--task-num=1', @args);
}

subtest 'TC-C1 the probe line reaches the wf files literally' => sub {
    my ($repo, $leaf) = fixture();
    my $f = write_file("$leaf/description.txt", encode('UTF-8', "$LINE\n"));
    my ($rc, $out, $err) = create($repo, "--description-file=$f");
    is($rc, 0, 'exit 0') or diag $err;
    my ($dir) = glob("$repo/implementation-guide/1-bugfix-*");
    ok($dir, 'task directory created');
    my $a = decode('UTF-8', read_file("$dir/a-task-plan.md") // '');
    ok(index($a, $LINE) >= 0, 'description rendered byte-equal');
    unlike($out . $err, qr/^(A|B)$/m, 'nothing was executed');
    ok(!-e $f, 'the file was removed');
};

subtest 'TC-C2 both forms is a usage error' => sub {
    my ($repo, $leaf) = fixture();
    my $f = write_file("$leaf/description.txt", "x\n");
    my ($rc, undef, $err) = create($repo, '--description=x', "--description-file=$f");
    is($rc, 1, 'exit 1');
    like($err, qr/exactly one of --description and --description-file/, 'says so');
    ok(!glob("$repo/implementation-guide/1-*"), 'nothing created');
};

subtest 'TC-C3 a multi-line file is refused' => sub {
    my ($repo, $leaf) = fixture();
    my $f = write_file("$leaf/description.txt", "one\ntwo\n");
    my ($rc, undef, $err) = create($repo, "--description-file=$f");
    is($rc, 1, 'exit 1');
    like($err, qr/--description-file: must be one line/, 'names the flag');
    ok(!glob("$repo/implementation-guide/1-*"), 'nothing created');
    ok(-e $f, 'the file is kept for a retry');
};

subtest 'TC-C4 a failed copy keeps the file' => sub {
    my ($repo, $leaf) = fixture();
    my $f = write_file("$leaf/description.txt", "alpha\n");
    File::Path::make_path("$repo/implementation-guide/1-chore-other");
    my ($rc) = create($repo, "--description-file=$f");
    isnt($rc, 0, 'refused');
    ok(-e $f, 'the file is kept');
};

subtest 'TC-C5 usage names --description-file' => sub {
    my ($repo) = fixture();
    my ($rc, $out) = run_cmd({ cwd => $repo },
        "$repo/.cwf/scripts/command-helpers/template-copier-v2.1", '--help');
    is($rc, 0, 'exit 0');
    like($out, qr/--description-file=PATH/, 'usage names it');
};

done_testing();
