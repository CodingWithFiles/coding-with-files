#!/usr/bin/env perl
#
# template-copier-base-path.t - Task 292: the task tree is fixed at
# implementation-guide/. Any other directory-structure.base-path (or the legacy
# snake_case key) is refused by name, with exit 2 and nothing created.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use Cwd qw(abs_path);
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(create_git_repo write_file read_file run_cmd repo_root);
use CWF::TaskPath qw(resolve_any);
use JSON::PP ();

CWFTest::Fixtures::tap_utf8();

my $LIVE = abs_path(repo_root());

# A fixture repo whose cwf-project.json has had $edit applied to its decoded form.
sub make_repo {
    my ($edit) = @_;
    my $repo = create_git_repo(tempdir(CLEANUP => 1)) or return;
    system('cp', '-a', "$LIVE/.cwf", "$repo/.cwf") == 0 or die "cp .cwf: $?";
    system('chmod', '-R', 'u+w', "$repo/.cwf") == 0 or die "chmod: $?";
    unlink "$repo/.cwf/task-stack", "$repo/.cwf/task-stack.lock";
    make_path("$repo/implementation-guide/7-chore-parent");
    # At the pool's version: a subtask is refused under any other (Task 302.6).
    require CWF::WorkflowFiles;
    write_file("$repo/implementation-guide/7-chore-parent/a-task-plan.md",
               "# parent\n\n## Task Reference\n- **Template Version**: "
             . CWF::WorkflowFiles::pool_version() . "\n");
    my $cfg = JSON::PP->new->decode(read_file("$LIVE/implementation-guide/cwf-project.json") // die "cwf-project.json: $!");
    $edit->($cfg) if $edit;
    write_file("$repo/implementation-guide/cwf-project.json", JSON::PP->new->pretty->encode($cfg));
    return $repo;
}

# Run the copier with cwd = $repo. Returns (stdout, stderr, rc).
sub copier {
    my ($repo, $num) = @_;
    my ($rc, $out, $err) = run_cmd({ chdir => $repo },
        "$repo/.cwf/scripts/command-helpers/template-copier-v2.1",
        q(--task-type=chore), "--task-num=$num", q(--description=base path));
    return ($out, $err, $rc);
}

sub tasks_named {
    my ($repo, $num) = @_;
    my @hits;
    my @stack = ($repo);
    while (my $d = shift @stack) {
        opendir my $dh, $d or next;
        for (grep { !/\A\.\.?\z/ && $_ ne '.git' && $_ ne '.cwf' } readdir $dh) {
            push @hits, "$d/$_" if /\A\Q$num\E-chore-/;
            push @stack, "$d/$_" if -d "$d/$_" && !-l "$d/$_";
        }
        closedir $dh;
    }
    return @hits;
}

plan skip_all => 'git unavailable' unless create_git_repo(tempdir(CLEANUP => 1));

for my $case (['key absent', sub { delete $_[0]{'directory-structure'}{'base-path'} }],
              ['implementation-guide', sub { $_[0]{'directory-structure'}{'base-path'} = 'implementation-guide' }]) {
    my ($name, $edit) = @$case;
    subtest "$name: task created where readers look" => sub {
        my $repo = make_repo($edit);
        my ($out, $err, $rc) = copier($repo, '8');
        is($rc, 0, 'exit 0') or diag $err;
        my ($t) = resolve_any('8', "$repo/implementation-guide");
        ok($t && -d $t->{full_path}, 'resolve_any finds the task');
    };
}

subtest 'subtask under a default parent: created' => sub {
    my $repo = make_repo();
    write_file("$repo/.cwf/task-stack", "7-chore-parent\n");
    my ($out, $err, $rc) = copier($repo, '7.1');
    is($rc, 0, 'exit 0') or diag $err;
    ok(-d "$repo/implementation-guide/7-chore-parent/7.1-chore-base-path", 'nested in its parent');
};

my @refused = (
    [ 'docs-tree', sub { $_[0]{'directory-structure'}{'base-path'} = 'docs-tree' },
      qr/directory-structure\.base-path is not supported: the task tree is fixed at implementation-guide/,
      'docs-tree' ],
    [ '../x', sub { $_[0]{'directory-structure'}{'base-path'} = '../x' },
      qr/directory-structure\.base-path is not supported/, '../x' ],
    [ 'array value', sub { $_[0]{'directory-structure'}{'base-path'} = ['arrvalue'] },
      qr/directory-structure\.base-path is not supported/, 'arrvalue' ],
    [ 'directory-structure a string', sub { $_[0]{'directory-structure'} = 'dsvalue' },
      qr/directory-structure in cwf-project\.json must be an object/, 'dsvalue' ],
    [ 'legacy snake_case', sub { $_[0]{directory_structure} = { base_path => 'legacyvalue' } },
      qr/directory_structure\.base_path is not supported/, 'legacyvalue' ],
    [ 'legacy section a string', sub { $_[0]{directory_structure} = 'lsvalue' },
      qr/directory_structure in cwf-project\.json must be an object/, 'lsvalue' ],
);
for my $c (@refused) {
    my ($name, $edit, $want, $secret) = @$c;
    subtest "$name: refused, nothing created" => sub {
        my $repo = make_repo($edit);
        my ($out, $err, $rc) = copier($repo, '8');
        is($rc, 2, 'exit 2 (not 1, not 255)') or diag $err;
        like($err, $want, 'names the key and the cause');
        like($err, qr/task not created/, 'and the consequence');
        is_deeply([tasks_named($repo, '8')], [], 'no task directory anywhere');
        unlike("$out$err", qr/\Q$secret\E/, 'the unvalidated value is not echoed') if defined $secret;
    };
}

done_testing();
