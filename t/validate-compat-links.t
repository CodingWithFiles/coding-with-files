#!/usr/bin/env perl
#
# validate-compat-links.t - Task 306 (e-testing-plan.md TC-11, validate half)
#
# The two doc-path compatibility links are checked by CWF::Validate::Templates:
# each must be a symlink whose readlink is exactly its target, and the target
# must exist. Every other state is a violation naming the path.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path remove_tree);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file run_cmd);
use CWF::Validate::Templates ();

CWFTest::Fixtures::tap_utf8();

my %LINK = ('workflow-steps' => 'phases', 'workflow-steps.md' => 'phases.md');

sub tree {
    my $root = tempdir(CLEANUP => 1);
    my $wf = "$root/.cwf/docs/workflow";
    make_path("$wf/phases");
    write_file("$wf/phases/requirements.md", "# r\n");
    write_file("$wf/phases.md", "# p\n");
    symlink($LINK{$_}, "$wf/$_") or die "symlink: $!" for sort keys %LINK;
    return ($root, $wf);
}

sub link_violations {
    my ($root) = @_;
    return grep { $_->{field} eq 'compat-link' } CWF::Validate::Templates::validate($root);
}

my ($root) = tree();
is(scalar(link_violations($root)), 0, 'the correct links pass');

# Each case breaks one link of a fresh tree whose workflow dir is $wf.
sub bad_cases {
    my ($wf, $old) = @_;
    return (
        'absent'            => sub { unlink "$wf/$old" },
        'a regular file'    => sub { unlink "$wf/$old"; write_file("$wf/$old", "x\n") },
        'a directory'       => sub { unlink "$wf/$old"; make_path("$wf/$old") },
        'an absolute target'=> sub { unlink "$wf/$old"; symlink("$wf/$LINK{$old}", "$wf/$old") },
        'retargeted ../x'   => sub { unlink "$wf/$old"; symlink('../x', "$wf/$old") },
        'retargeted other'  => sub { unlink "$wf/$old"; symlink('other', "$wf/$old") },
        'dangling'          => sub { remove_tree("$wf/$LINK{$old}") },
    );
}

for my $old (sort keys %LINK) {
    my @cases = do { my %c = bad_cases('', $old); sort keys %c };
    for my $case (@cases) {
        my ($r, $w) = tree();
        my %bad = bad_cases($w, $old);
        $bad{$case}->();
        my @v = link_violations($r);
        is(scalar @v, 1, "$old $case: one violation");
        is($v[0]{file}, ".cwf/docs/workflow/$old", "$old $case: names the path");
    }
}

# The live tree, as cwf-manage validate sees it.
is(scalar(link_violations("$FindBin::Bin/..")), 0, 'the repository links pass');

my $checker = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-check-tree-symlinks";
SKIP: {
    skip 'cwf-check-tree-symlinks not present', 1 unless -x $checker;
    my ($rc, $out, $err) = run_cmd({ chdir => "$FindBin::Bin/.." }, $checker, ".cwf");
    is($rc, 0, 'cwf-check-tree-symlinks accepts both links') or diag("$out$err");
}

done_testing();
