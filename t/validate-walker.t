#!/usr/bin/env perl
#
# t/validate-walker.t - Task 289.4 (TC numbers: its e-testing-plan.md): the two
# task-tree validators on the shared walker. Valid trees report what the
# pre-289.4 validators reported, at the library and at the command layer
# (literals in t/data/validate-walker/golden.json, captured once from the
# unchanged code and never re-captured).
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use JSON::PP ();
use File::Basename ();
use File::Path qw(make_path);
use CWFTest::Fixtures qw(isolate_git read_file write_file run_cmd validate_repo
                         create_task_chain mode_guard permissions_enforced);
use CWFTest::ValidateTree qw(TREES build_tree observe);

CWFTest::Fixtures::tap_utf8();

local %ENV = %ENV;
isolate_git(tempdir(CLEANUP => 1));

# cwf-manage validate in $repo: ($exit, @readable), each **Readable** violation
# as [$category, $file], and the whole stdout and stderr for diagnosis.
sub readable {
    my ($repo) = @_;
    local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($repo);
    my ($rc, $out, $err) = run_cmd({ chdir => $repo }, "$repo/.cwf/scripts/cwf-manage", 'validate');
    my @r;
    push @r, [$1, $2] while $out =~ /^\[(\w+)\] ([^\n]*)\n  Field:    \*\*Readable\*\*$/mg;
    return ($rc, \@r, "$out$err");
}

my $golden = CWFTest::Fixtures::must_read_json("$FindBin::Bin/data/validate-walker/golden.json");

subtest 'TC-1 (AC11): each tree reports what the pre-289.4 validators reported' => sub {
    for my $name (TREES()) {
        my ($repo) = build_tree($name) or plan skip_all => 'git unavailable';
        my $got  = observe($repo);
        # The unmigrated-tree count (Task 302.6) is new to this output, and the
        # literal predates it: its one line is set aside, nothing else.
        $got->{cmd}{stdout} =~ s/^\[CWF\] validate: WORKFLOW - \d+ task tree\(s\) use the deprecated v2\.1 format[^\n]*\n//m
            if ref $got->{cmd} eq 'HASH' && defined $got->{cmd}{stdout};
        my $want = $golden->{$name} or do { fail("$name: no literal"); next };
        is_deeply($got->{lib}, $want->{lib}, "$name: library layer");
        is_deeply($got->{cmd}, $want->{cmd}, "$name: cwf-manage validate --verbose");
    }
};

subtest 'TC-6 (FR1): a root that is not a directory is reported once' => sub {
    my $repo = validate_repo() or plan skip_all => 'git unavailable';
    my $ig = "$repo/implementation-guide";
    rename $ig, "$repo/ig-real" or die "rename: $!";
    write_file($ig, "not a directory\n");
    my ($rc, $r, $all) = readable($repo);
    is($rc, 1, 'a file: exit 1') or diag $all;
    is_deeply($r, [['WORKFLOW', 'implementation-guide/']], 'a file: one violation') or diag $all;
    unlink $ig or die "unlink: $!";
  SKIP: {
        skip 'symlink unsupported', 2 unless eval { symlink("$repo/README.md", $ig) };
        ($rc, $r, $all) = readable($repo);
        is($rc, 1, 'a link to a file: exit 1');
        is_deeply($r, [['WORKFLOW', 'implementation-guide/']], 'a link to a file: one violation') or diag $all;
    }
    done_testing();
};

subtest 'TC-7/7d (AC1): an unreadable directory is reported once, by Workflow' => sub {
    my $repo = validate_repo('5.1-bugfix-a') or plan skip_all => 'git unavailable';
    my $ig = "$repo/implementation-guide";
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($ig);
    for my $case (['5-feature-p/5.1-bugfix-a', '5-feature-p/5.1-bugfix-a/'],
                  ['5-feature-p', '5-feature-p/'],
                  ['', 'implementation-guide/']) {
        my ($rel, $label) = @$case;
        my $dir = length $rel ? "$ig/$rel" : $ig;
        for my $mode (0000, 0400) {
            my $g = mode_guard($dir);
            chmod $mode, $dir or die "chmod: $!";
            my ($rc, $r, $all) = readable($repo);
            is($rc, 1, sprintf('%s at %04o: exit 1', $label, $mode)) or diag $all;
            is_deeply($r, [['WORKFLOW', $label]], sprintf('%s at %04o: one WORKFLOW violation', $label, $mode))
                or diag $all;
        }
    }
    done_testing();
};

subtest 'TC-7b/7c (AC1): an unprintable or out-of-rule location is still reported once' => sub {
    my $repo = validate_repo() or plan skip_all => 'git unavailable';
    my $ig = "$repo/implementation-guide";
    my ($esc) = eval { (create_task_chain("$ig/5-feature-p", "5.1-bugfix-a\e[31m"))[0] }
        or plan skip_all => 'filesystem rejects the name';
    plan skip_all => 'chmod 0000 is not enforced here' unless permissions_enforced($esc);
    my $g = mode_guard($esc);
    chmod 0000, $esc or die "chmod: $!";
    my ($rc, $r, $all) = readable($repo);
    is_deeply($r, [['WORKFLOW', '(unprintable task path) [5/5.1]/']], 'ESC-named: one violation, withheld');
    unlike($all, qr/\e/, 'ESC-named: no 0x1B in the output');
    undef $g;

    my $junk = "$ig/8x-junk/8x.1-bugfix-locked";
    make_path($junk);
    write_file("$junk/a.md", "# x\n");
    my $g2 = mode_guard($junk);
    chmod 0000, $junk or die "chmod: $!";
    chmod 0700, $esc;
    ($rc, $r, $all) = readable($repo);
    is_deeply($r, [['WORKFLOW', '8x-junk/8x.1-bugfix-locked/']], 'under 8x-junk/: one violation') or diag $all;
    done_testing();
};

done_testing();
