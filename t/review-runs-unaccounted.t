#!/usr/bin/env perl
# review_runs_unaccounted — preserved review runs a phase file does not name
# (Task 302.3, b- FR4, c- D4; e- TC-L6). Constructed trees only: real task
# records may be edited or pruned, so they are checked once in g-, not here.
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use File::Path qw(make_path);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::TaskState qw(review_runs_unaccounted);
use CWFTest::Fixtures qw(write_file tap_utf8);
tap_utf8();

my $A = 'a' x 12;
my $CS = 'changeset-reviews/implementation-exec';

# A task directory with an f- file reading $f_text and the given run directories.
sub task {
    my (%o) = @_;
    my $dir = tempdir(CLEANUP => 1) . '/1-feature-x';
    make_path($dir);
    write_file("$dir/f-implementation-exec.md", $o{f} // "# Exec\n") unless $o{no_f};
    write_file("$dir/$_", $o{files}{$_}) for keys %{ $o{files} || {} };
    make_path("$dir/$_") for @{ $o{runs} || [] };
    return $dir;
}

sub got { [map { "$_->{dir} $_->{why}" } review_runs_unaccounted($_[0])] }

subtest 'named by Run key, by Report, or in backticked prose: silent' => sub {
    my $dir = task(runs => ["$CS/$A-100", "$CS/$A-200", "$CS/$A-300", "$CS/$A-400"],
                   f => "# Exec\n\nRun key: `$A-200`\n\n"
                      . "Report: `implementation-guide/1-feature-x/$CS/$A-300/security.md`\n\n"
                      . "The split review `$A-400` covered the rest.\n");
    is_deeply(got($dir), [], 'nothing to report; the earlier run is silent too');
};

subtest 'a later unnamed run, and an unnamed run with no epoch' => sub {
    my $dir = task(runs => ["$CS/$A-100", "$CS/$A-200", "$CS/" . ('b' x 12)],
                   f => "Run key: `$A-100`\n");
    is_deeply(got($dir), ["$CS/$A-200 later-unnamed", "$CS/" . ('b' x 12) . ' unordered']);
};

subtest 'a phase file that names no run is one skip' => sub {
    my $dir = task(runs => ["$CS/$A-100", "$CS/$A-200"], f => "# Exec\nno key here\n");
    is_deeply(got($dir), ["$CS skip"]);
};

subtest 'malformed names, non-directories and symlinks' => sub {
    my $dir = task(runs => ["$CS/$A-100", "$CS/not-a-key", "$CS/x\e[31m"],
                   f => "Run key: `$A-100`\n");
    write_file("$dir/$CS/stray.md", "x\n");
    symlink("$dir/$CS/$A-100", "$dir/$CS/$A-500") or die $!;
    is_deeply(got($dir), ["$CS/$A-500 symlink", "$CS/not-a-key malformed",
                          "$CS/stray.md malformed", "$CS/x\e[31m malformed"],
              'each named, escape sequence and all (the guard prints through printable)');
};

subtest 'Task 322 TC-30: a stray rest- record is malformed; the run records are not' => sub {
    my $dir = task(runs => ["$CS/$A-100"], f => "Run key: `$A-100`\n");
    write_file("$dir/$CS/$_", "x\n") for qw(rest-x blank migrated discarded);
    is_deeply(got($dir), ["$CS/rest-x malformed"], 'rest-x is an unknown name');
};

subtest 'a symlinked level is not descended' => sub {
    my $dir = task(f => "Run key: `$A-100`\n");
    my $away = tempdir(CLEANUP => 1);
    make_path("$away/$A-100", "$dir/changeset-reviews");
    symlink($away, "$dir/$CS") or die $!;
    is_deeply(got($dir), ["$CS symlink"]);
    my $top = task();
    symlink($away, "$top/plan-reviews") or die $!;
    is_deeply(got($top), ['plan-reviews symlink'], 'a family level too');
};

subtest 'an unreadable level' => sub {
    plan skip_all => 'root reads a mode-000 directory' if $> == 0;
    my $dir = task(runs => ["$CS/$A-100"], f => "Run key: `$A-100`\n");
    chmod 0000, "$dir/$CS" or die $!;
    my $got = got($dir);
    chmod 0700, "$dir/$CS";
    is_deeply($got, ["$CS unreadable"]);
};

subtest 'a missing phase file gives review_wf_file\'s reason' => sub {
    my $dir = task(no_f => 1, runs => ["$CS/$A-100"]);
    is_deeply(got($dir), ["$CS wf-absent"]);
};

subtest 'plan-reviews/design maps to the design plan' => sub {
    my $D = 'plan-reviews/design';
    my $dir = task(runs => ["$D/$A-100", "$D/$A-200"],
                   files => { 'c-design-plan.md' => "# Design\n\n## Plan Review — design\n\n"
                                                  . "Run key: `$A-100`\n" });
    is_deeply(got($dir), ["$D/$A-200 later-unnamed"], 'mapped, not unmapped');
};

subtest '302.2\'s shape: split-review runs named only in prose' => sub {
    my @runs = map { "$CS/$A-$_" } 100, 200, 300;
    my $named = task(runs => \@runs,
                     f => "Run key: `$A-100`\n\nSplit reviews `$A-200` and `$A-300`.\n");
    is_deeply(got($named), [], 'mentioned: silent');
    my $unnamed = task(runs => \@runs, f => "Run key: `$A-100`\n");
    is_deeply(got($unnamed), ["$CS/$A-200 later-unnamed", "$CS/$A-300 later-unnamed"],
              'not mentioned: two later-unnamed');
};

subtest 'no reviews tree at all is nothing' => sub {
    is_deeply(got(task()), []);
};

done_testing;
