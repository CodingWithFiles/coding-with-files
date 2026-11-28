#!/usr/bin/env perl
# cwf-laydown-prepare (Task 313.3, c- D4): the release check, the clear that
# keeps the owner's kept files, the 0700 directories and the kept-file list.
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use File::Copy ();
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file write_file);
CWFTest::Fixtures::tap_utf8();

my $root   = "$FindBin::Bin/..";
my $HELPER = "$root/.cwf/scripts/command-helpers/cwf-laydown-prepare";
my @PAIRS  = ('.cwf:.cwf', '.claude/skills:.cwf-skills', '.claude/rules:.cwf-rules',
              '.claude/agents:.cwf-agents');

use File::Path ();
sub mkpath { File::Path::make_path($_[0]) }

# A release clone: the repo's manifest, a nested directory and a file.
sub make_source {
    my $s = tempdir(CLEANUP => 1);
    mkpath("$s/.cwf/scripts/command-helpers");
    mkpath("$s/.claude/skills/cwf-x");
    File::Copy::copy("$root/.cwf/install-manifest.json", "$s/.cwf/install-manifest.json") or die $!;
    write_file("$s/.cwf/scripts/command-helpers/h", "x\n");
    write_file("$s/.claude/skills/cwf-x/SKILL.md", "x\n");
    return $s;
}

sub run_in {
    my ($dir, @args) = @_;
    return CWFTest::Fixtures::run_cmd({ chdir => $dir, stderr => 'merge' }, $HELPER, @args);
}

subtest 'release carrying a kept path: exit 5, tree unchanged' => sub {
    my $s = make_source();
    mkpath("$s/.cwf/tool-check/bash");
    write_file("$s/.cwf/tool-check/bash/settings.local.json", "{}\n");
    my $d = tempdir(CLEANUP => 1);
    mkdir "$d/.cwf"; write_file("$d/.cwf/old", "x\n");
    my ($rc, $out) = run_in($d, "--source=$s", @PAIRS);
    is($rc, 5, 'exit 5');
    like($out, qr{\.cwf/tool-check/bash/settings\.local\.json}, 'names the path');
    ok(-e "$d/.cwf/old", 'nothing cleared');
};

subtest 'clear keeps kept files; directories are 0700; list holds the kept files' => sub {
    my $s = make_source();
    my $d = tempdir(CLEANUP => 1);
    mkpath("$d/.cwf/tool-check/bash"); mkpath("$d/.cwf/old-dir"); mkpath("$d/.cwf-skills/gone");
    write_file("$d/.cwf/task-stack", "t\n");
    write_file("$d/.cwf/tool-check/bash/settings.json", "{}\n");
    write_file("$d/.cwf/tool-check/bash/other.json", "{}\n");
    write_file("$d/.cwf/old-dir/f", "x\n");
    write_file("$d/.cwf/stale", "x\n");
    symlink '/etc', "$d/.cwf/a-link" or die $!;
    my $list = "$d/kept.list";
    my ($rc, $out) = run_in($d, "--source=$s", "--list-kept=$list", @PAIRS);
    is($rc, 0, 'exit 0') or diag $out;
    is(read_file("$d/.cwf/task-stack"), "t\n", 'runtime file kept');
    is(read_file("$d/.cwf/tool-check/bash/settings.json"), "{}\n", 'layer kept');
    ok(!-e "$d/.cwf/tool-check/bash/other.json", 'a non-kept sibling removed');
    ok(!-e "$d/.cwf/stale" && !-e "$d/.cwf/old-dir" && !-e "$d/.cwf-skills/gone", 'the rest cleared');
    ok(!-l "$d/.cwf/a-link" && -d '/etc', 'a link removed, not followed');
    for my $dir ('.cwf', '.cwf/scripts', '.cwf/scripts/command-helpers', '.cwf-skills/cwf-x') {
        is((lstat "$d/$dir")[2] & 07777, 0700, "$dir is 0700");
    }
    is(read_file($list), ".cwf/task-stack\0.cwf/tool-check/bash/settings.json\0", 'the kept-file list');
    is((stat $list)[2] & 07777, 0600, 'the list is 0600');
};

subtest 'an empty kept list' => sub {
    my $s = make_source();
    my $d = tempdir(CLEANUP => 1);
    my ($rc) = run_in($d, "--source=$s", "--list-kept=$d/k", @PAIRS);
    is($rc, 0, 'exit 0');
    is(read_file("$d/k"), '', 'an empty list');
};

subtest 'a .cwf symlink as a leading component is removed as a link' => sub {
    my $s = make_source();
    my $d = tempdir(CLEANUP => 1);
    my $elsewhere = tempdir(CLEANUP => 1);
    write_file("$elsewhere/task-stack", "t\n");
    symlink $elsewhere, "$d/.cwf" or die $!;
    my ($rc, $out) = run_in($d, "--source=$s", "--list-kept=$d/k", @PAIRS);
    is($rc, 0, 'exit 0') or diag $out;
    ok(!-l "$d/.cwf" && -d "$d/.cwf", '.cwf is now a real directory');
    ok(-e "$elsewhere/task-stack", 'the link target is untouched');
    is(read_file("$d/k"), '', 'nothing listed through the link');
};

subtest 'a component named * matches only itself' => sub {
    my $s = make_source();
    my $d = tempdir(CLEANUP => 1);
    mkpath("$d/.cwf/tool-check/*"); mkpath("$d/.cwf/tool-check/bash");
    write_file("$d/.cwf/tool-check/*/settings.local.json", "{}\n");
    write_file("$d/.cwf/tool-check/bash/settings.local.json", "{}\n");
    my ($rc) = run_in($d, "--source=$s", "--list-kept=$d/k", @PAIRS);
    is($rc, 0, 'exit 0');
    is(read_file("$d/k"),
       ".cwf/tool-check/*/settings.local.json\0.cwf/tool-check/bash/settings.local.json\0",
       'each listed by its own name');
};

subtest 'any other failure exits 1' => sub {
    my $s = make_source();
    my $d = tempdir(CLEANUP => 1);
    my ($rc, $out) = run_in($d, "--source=$s", '.cwf:../x');
    is($rc, 1, 'an unsafe pair: exit 1');
    like($out, qr/unsafe path/, 'says why');
    ($rc, $out) = run_in($d, "--source=$s", ".cwf:a\e[31m/../x");
    is($rc, 1, 'a control byte in an argument: exit 1');
    unlike($out, qr/\e/, 'no raw control byte reaches the terminal');
    like($out, qr/a\\x\{1b\}\[31m/, 'it is shown escaped');
    ($rc) = run_in($d, '.cwf:.cwf');
    is($rc, 1, 'no --source: exit 1');
    mkdir "$d/.cwf"; write_file("$d/.cwf/scripts", "a file where a directory goes\n");
    my $t = tempdir(CLEANUP => 1);
    symlink $t, "$d/.cwf-skills" or die $!;
    ($rc) = run_in($d, "--source=$s", @PAIRS);
    is($rc, 0, 'a file in the way is cleared first');
};

done_testing();
