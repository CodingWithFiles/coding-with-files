#!/usr/bin/env perl
#
# shell-paths.t — the live shell paths of Task 303.1 A1 (b- AC8).
#
# A one-element exec or system whose single string holds a shell
# metacharacter is handed to /bin/sh, and a checkout path is exactly such a
# string. Each site is run with no arguments from a checkout whose path holds a
# space, `;` and `$`: its program must run and no shell may (a shell would run
# the `touch` hidden in the path). VersionRouter's case is in versionrouter.t.
#
# Isolation: everything under a throwaway tempdir; the lib is linked, not copied.
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Path qw(make_path);
use File::Spec;
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file read_file run_cmd tap_utf8);
tap_utf8();

my $REPO = File::Spec->rel2abs("$FindBin::Bin/..");
my $CH   = '.cwf/scripts/command-helpers';

# A checkout whose path a shell would split and run, with the lib linked in.
sub meta_checkout {
    my $tmp  = tempdir(CLEANUP => 1);
    my $meta = "$tmp/a b;touch shell-ran;\$x";
    make_path("$meta/$CH");
    symlink("$REPO/.cwf/lib", "$meta/.cwf/lib") or die "symlink: $!";
    return ($tmp, $meta);
}

sub copy_script {
    my ($meta, $rel) = @_;
    my $src = read_file("$REPO/$rel") // die "read $rel";
    make_path(File::Basename::dirname("$meta/$rel"));
    write_file("$meta/$rel", $src, 0700);
}

sub stub {
    my ($tmp, $path) = @_;
    write_file($path, "#!/bin/sh\ntouch \"$tmp/target-ran\"\n", 0700);
}

sub ran_clean {
    my ($tmp, $what) = @_;
    ok(!-e "$tmp/shell-ran", "$what: no shell ran");
    ok(-e "$tmp/target-ran", "$what: its program ran");
}

require File::Basename;
for my $disp (['context-manager', 'location'], ['task-workflow', 'next-num'],
              ['workflow-manager', 'status']) {
    my ($name, $sub) = @$disp;
    subtest "$name $sub with no arguments runs no shell" => sub {
        my ($tmp, $meta) = meta_checkout();
        copy_script($meta, "$CH/$name");
        make_path("$meta/$CH/$name.d");
        stub($tmp, "$meta/$CH/$name.d/$sub");
        run_cmd({ chdir => $tmp }, "$meta/$CH/$name", $sub);
        ran_clean($tmp, $name);
    };
}

subtest 'task-workflow.d/create with no arguments runs no shell' => sub {
    my ($tmp, $meta) = meta_checkout();
    copy_script($meta, "$CH/task-workflow.d/create");
    stub($tmp, "$meta/$CH/template-copier-v2.1");
    run_cmd({ chdir => $tmp }, "$meta/$CH/task-workflow.d/create");
    ran_clean($tmp, 'create');
};

subtest 'cwf-manage runs the settings merge with no shell' => sub {
    my ($tmp, $meta) = meta_checkout();
    stub($tmp, "$meta/$CH/cwf-claude-settings-merge");
    run_cmd({ chdir => $tmp }, $^X, "-I$REPO/.cwf/lib", '-e',
        'do $ARGV[0] or die $@ || $!; main::run_settings_merge($ARGV[1])',
        "$REPO/.cwf/scripts/cwf-manage", $meta);
    ran_clean($tmp, 'cwf-manage');
};

done_testing();
