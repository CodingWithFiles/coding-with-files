#!/usr/bin/env perl
#
# context-manager-version.t — Task 292. `context-manager version` takes the
# current template version from the shipped pool template, not a constant.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file read_file run_cmd repo_root install_cwf tap_utf8);
tap_utf8();

my $REPO = repo_root();
my $VERSION = "$REPO/.cwf/scripts/command-helpers/context-manager.d/version";

sub task_file {
    my ($dir, $v) = @_;
    my $field = defined $v ? "- **Template Version**: $v\n" : '';
    write_file("$dir/a-task-plan.md",
        "# T\n\n## Task Reference\n- **Tracker ID**: x\n$field\n## Status\n**Status**: Backlog\n");
}

sub run {
    my ($script, @args) = @_;
    my ($rc, $out, $err) = run_cmd({}, $script, @args);
    return ($rc, $out . $err);
}

my $pool = "$REPO/.cwf/templates/pool/a-task-plan.md.template";
my ($current) = (read_file($pool) // die "$pool: $!")
    =~ /^- \*\*Template Version\*\*: (\S+)$/m;
ok(defined $current, "pool template carries a version ($current)");

{
    my $d = tempdir(CLEANUP => 1);
    task_file($d, $current);
    my ($rc, $out) = run($VERSION, $d, 'a-task-plan.md');
    is($rc, 0, 'a current-version task file exits 0') or diag $out;
    unlike($out, qr/Warning|Upgrade/, 'with no warning or upgrade advice');

    my ($jrc, $json) = run($VERSION, $d, 'a-task-plan.md', '--format=json');
    is($jrc, 0, 'json: exit 0');
    like($json, qr/"expected_version": "\Q$current\E"/, 'json carries expected_version');
    unlike($json, qr/cig_software_version/, 'json has no cig_software_version');
}
{
    my $d = tempdir(CLEANUP => 1);
    task_file($d, '2.0');
    my ($rc, $out) = run($VERSION, $d, 'a-task-plan.md');
    is($rc, 3, 'a v2.0 file exits 3');
    like($out, qr/upgrading to version \Q$current\E/, 'and advises the current version');
}
{
    my $d = tempdir(CLEANUP => 1);
    task_file($d, undef);
    my ($rc, $out) = run($VERSION, $d, 'a-task-plan.md');
    is($rc, 3, 'a file with no Template Version field exits 3');
    like($out, qr/Missing Required Fields:\n  - Template Version/, 'and reports the missing field');
}

# A copied .cwf/ tree, so the pool template can be changed without touching the
# real one.
my $copy = sub {
    my $root = install_cwf(tempdir(CLEANUP => 1));
    return ($root, "$root/.cwf/scripts/command-helpers/context-manager.d/version");
};
{
    my ($root, $script) = $copy->();
    my $tpl = "$root/.cwf/templates/pool/a-task-plan.md.template";
    my $text = read_file($tpl) // die "$tpl: $!";
    $text =~ s/^(- \*\*Template Version\*\*: )\S+$/${1}2.2/m or die 'no version line';
    write_file($tpl, $text);
    my $d = tempdir(CLEANUP => 1);
    task_file($d, '2.2');
    my ($rc, $out) = run($script, $d, 'a-task-plan.md');
    is($rc, 0, 'a bumped pool template is honoured with no code change') or diag $out;
}
{
    my ($root, $script) = $copy->();
    unlink "$root/.cwf/templates/pool/a-task-plan.md.template" or die $!;
    my $d = tempdir(CLEANUP => 1);
    task_file($d, $current);
    my ($rc, $out) = run($script, $d, 'a-task-plan.md');
    is($rc, 1, 'no pool template exits 1');
    like($out, qr/cannot read the current template version from .*a-task-plan\.md\.template/,
         'naming the path');
}

# Task 302.6 (D9): v2.1 stays supported beside a newer pool.
{
    my ($root, $script) = $copy->();
    my $tpl = "$root/.cwf/templates/pool/a-task-plan.md.template";
    my $text = read_file($tpl) // die "$tpl: $!";
    $text =~ s/^(- \*\*Template Version\*\*: )\S+$/${1}2.2/m or die 'no version line';
    write_file($tpl, $text);
    my $d = tempdir(CLEANUP => 1);
    task_file($d, '2.1');
    my ($rc, $out) = run($script, $d, 'a-task-plan.md');
    is($rc, 0, 'a 2.1 file under a 2.2 pool is supported') or diag $out;
}

# Task 302.6: `context-manager hierarchy` names a refused format version.
{
    my $root = tempdir(CLEANUP => 1);
    my $dir = "$root/implementation-guide/1-feature-mixed";
    write_file("$dir/a-task-plan.md", "# T\n\n## Task Reference\n- **Template Version**: 2.1\n");
    write_file("$dir/f-implementation-exec.md", "# T\n\n## Task Reference\n- **Template Version**: 2.2\n");
    my $cm = "$REPO/.cwf/scripts/command-helpers/context-manager";
    my ($rc, $out, $err) = run_cmd({ chdir => $root }, $cm, 'hierarchy', '1');
    like($out, qr/^Format: format-version-mixed$/m, 'hierarchy prints the format_error')
        or diag "$out$err";
}

done_testing();
