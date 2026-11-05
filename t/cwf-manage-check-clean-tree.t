#!/usr/bin/env perl
#
# cwf-manage-check-clean-tree.t — Unit tests for check_clean_tree.
#
# Loads cwf-manage via do() (main() does not run under do),
# then overrides main::die_msg so failure paths are catchable via eval{}.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use File::Temp qw(tempdir);
use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');
use lib File::Spec->catdir($FindBin::Bin, 'lib');
use CWFTest::Fixtures qw(write_file tap_utf8);
tap_utf8();

my $SCRIPT = File::Spec->catfile(
    $FindBin::Bin, '..', '.cwf', 'scripts', 'cwf-manage'
);

# Load the script: its `main() unless caller` keeps main() from running under do.
do $SCRIPT;
die "Failed to load $SCRIPT: $@" if $@;

# Override die_msg so failure paths are catchable. The original calls exit 1,
# which would terminate the test process before assertions could run.
{
    no warnings 'redefine', 'once';
    *main::die_msg = sub { die "[CWF] ERROR: @_\n" };
}

sub make_baseline_repo {
    my $dir = tempdir(CLEANUP => 1);
    system("git", "-C", $dir, "init", "-q") == 0                                or die "git init failed";
    system("git", "-C", $dir, "config", "user.email", "test\@example.com") == 0 or die "git config failed";
    system("git", "-C", $dir, "config", "user.name",  "Test") == 0              or die "git config failed";
    mkdir "$dir/.cwf" or die $!;
    write_file("$dir/.cwf/version",
        "cwf_method=copy\ncwf_source=https://example.com/x.git\ncwf_version=v0.0.1\n");
    system("git", "-C", $dir, "add", ".") == 0                       or die "git add failed";
    system("git", "-C", $dir, "commit", "-q", "-m", "init") == 0     or die "git commit failed";
    return $dir;
}

#==============================================================================
# check_clean_tree — pre-flight working-tree dirtiness check
#==============================================================================

subtest 'TC-1: clean tree -> returns without dying' => sub {
    plan tests => 1;
    my $dir = make_baseline_repo();
    eval { main::check_clean_tree($dir) };
    is($@, '', 'no die on clean tree');
};

subtest 'TC-2: dirty tree (tracked + untracked) -> dies, lists both' => sub {
    plan tests => 4;
    my $dir = make_baseline_repo();
    my ($ok, $why) = CWF::IO::append_text("$dir/.cwf/version", "extra=1\n", create => 1);
    $ok or die "append $dir/.cwf/version: $why";
    write_file("$dir/.cwf/notes.md", "scratch\n");
    eval { main::check_clean_tree($dir) };
    like($@, qr{Working tree has uncommitted changes}, 'dies with header');
    like($@, qr{\.cwf/version},                         'mentions tracked-modified path');
    like($@, qr{notes\.md},                             'mentions untracked path');
    like($@, qr{git stash},                             'recipe present in message');
};

subtest 'TC-3: git status fails -> dies with check-failure message' => sub {
    plan tests => 1;
    eval { main::check_clean_tree('/nonexistent/path') };
    like($@, qr{Failed to check working tree status}, 'dies on git-status failure');
};

subtest 'TC-4: tree dirty only by .cwf/.update.lock -> returns without dying' => sub {
    plan tests => 1;
    my $dir = make_baseline_repo();
    write_file("$dir/.cwf/.update.lock", '');
    eval { main::check_clean_tree($dir) };
    is($@, '', 'lock-only tree treated as clean');
};

subtest 'TC-5: lock + real dirty path -> dies, lists real path only' => sub {
    plan tests => 3;
    my $dir = make_baseline_repo();
    write_file("$dir/.cwf/.update.lock", '');
    write_file("$dir/.cwf/notes.md", "scratch\n");
    eval { main::check_clean_tree($dir) };
    like($@,   qr{Working tree has uncommitted changes}, 'dies on the real dirty path');
    like($@,   qr{notes\.md},                            'lists the real untracked path');
    unlike($@, qr{\.update\.lock},                       'lock excluded from the dirty list');
};

done_testing();
