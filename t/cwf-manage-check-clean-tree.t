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
use CWFTest::Fixtures qw(read_file write_file tap_utf8);
use CWF::KeptPaths ();
tap_utf8();

# The runtime matchers from this repo's own manifest: the set an update exempts.
my $M = CWF::KeptPaths::runtime_matchers(
    read_file(File::Spec->catfile($FindBin::Bin, '..', '.cwf', 'install-manifest.json')));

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
    eval { main::check_clean_tree($dir, $M) };
    is($@, '', 'no die on clean tree');
};

subtest 'TC-2: dirty tree (tracked + untracked) -> dies, lists both' => sub {
    plan tests => 4;
    my $dir = make_baseline_repo();
    my ($ok, $why) = CWF::IO::append_text("$dir/.cwf/version", "extra=1\n", create => 1);
    $ok or die "append $dir/.cwf/version: $why";
    write_file("$dir/.cwf/notes.md", "scratch\n");
    eval { main::check_clean_tree($dir, $M) };
    like($@, qr{Working tree has uncommitted changes}, 'dies with header');
    like($@, qr{\.cwf/version},                         'mentions tracked-modified path');
    like($@, qr{notes\.md},                             'mentions untracked path');
    like($@, qr{git stash},                             'recipe present in message');
};

subtest 'TC-3: git status fails -> dies with check-failure message' => sub {
    plan tests => 1;
    eval { main::check_clean_tree('/nonexistent/path', $M) };
    like($@, qr{Failed to check working tree status}, 'dies on git-status failure');
};

subtest 'TC-4: tree dirty only by .cwf/.update.lock -> returns without dying' => sub {
    plan tests => 1;
    my $dir = make_baseline_repo();
    write_file("$dir/.cwf/.update.lock", '');
    eval { main::check_clean_tree($dir, $M) };
    is($@, '', 'lock-only tree treated as clean');
};

subtest 'TC-5: lock + real dirty path -> dies, lists real path only' => sub {
    plan tests => 3;
    my $dir = make_baseline_repo();
    write_file("$dir/.cwf/.update.lock", '');
    write_file("$dir/.cwf/notes.md", "scratch\n");
    eval { main::check_clean_tree($dir, $M) };
    like($@,   qr{Working tree has uncommitted changes}, 'dies on the real dirty path');
    like($@,   qr{notes\.md},                            'lists the real untracked path');
    unlike($@, qr{\.update\.lock},                       'lock excluded from the dirty list');
};

#==============================================================================
# Task 313.3 (AC1): untracked runtime files are exempt; nothing else is
#==============================================================================

sub refuses_naming {
    my ($dir, $path, $name) = @_;
    eval { main::check_clean_tree($dir, $M) };
    like($@, qr{\Q$path\E}, "$name: refuses, naming $path");
}

subtest 'AC1: every untracked runtime file present, no .gitignore lines -> clean' => sub {
    my $dir = make_baseline_repo();
    write_file("$dir/.cwf/$_", "x\n")
        for 'task-stack', 'task-stack.lock', '.update.lock', 'sandbox-violations.log',
            'changeset-review-capture.log';
    mkdir "$dir/.cwf/tool-check"; mkdir "$dir/.cwf/tool-check/bash";
    write_file("$dir/.cwf/tool-check/bash/settings.local.json", "{}\n");
    eval { main::check_clean_tree($dir, $M) };
    is($@, '', 'proceeds');
};

subtest 'AC1: what still refuses' => sub {
    my $dir = make_baseline_repo();
    write_file("$dir/.cwf/notes.md", "x\n");
    refuses_naming($dir, '.cwf/notes.md', 'another untracked file');

    $dir = make_baseline_repo();
    write_file("$dir/.cwf/task-stack.old", "x\n");
    refuses_naming($dir, '.cwf/task-stack.old', 'a sibling of a runtime file');

    $dir = make_baseline_repo();
    mkdir "$dir/.cwf/tool-check"; mkdir "$dir/.cwf/tool-check/a"; mkdir "$dir/.cwf/tool-check/a/b";
    write_file("$dir/.cwf/tool-check/a/b/settings.local.json", "{}\n");
    refuses_naming($dir, '.cwf/tool-check/a/b/settings.local.json', 'a nested settings.local.json');

    $dir = make_baseline_repo();
    symlink '/etc/hostname', "$dir/.cwf/task-stack" or die $!;
    refuses_naming($dir, '.cwf/task-stack', 'a runtime path that is a symlink');

    $dir = make_baseline_repo();
    mkdir "$dir/.cwf/task-stack"; write_file("$dir/.cwf/task-stack/x", "x\n");
    refuses_naming($dir, '.cwf/task-stack/x', 'a runtime path that is a directory');

    $dir = make_baseline_repo();
    write_file("$dir/.cwf/task-stack", "a\n");
    system('git', '-C', $dir, 'add', '-f', '.cwf/task-stack') == 0 or die;
    system('git', '-C', $dir, 'commit', '-q', '-m', 'track it') == 0 or die;
    write_file("$dir/.cwf/task-stack", "b\n");
    refuses_naming($dir, '.cwf/task-stack', 'a modified runtime file HEAD tracks');

    $dir = make_baseline_repo();
    unlink "$dir/.cwf/version" or die;
    refuses_naming($dir, '.cwf/version', 'a deleted file');

    $dir = make_baseline_repo();
    write_file("$dir/.cwf/staged", "x\n");
    system('git', '-C', $dir, 'add', '.cwf/staged') == 0 or die;
    refuses_naming($dir, '.cwf/staged', 'a staged file');
};

done_testing();
