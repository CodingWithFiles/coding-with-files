#!/usr/bin/env perl
#
# cwf-set-status.t - Tests for cwf-set-status helper script
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(run_cmd write_file must_read_text tap_utf8);
tap_utf8();

my $SCRIPT = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-set-status";

my $CONFIG_JSON = <<'JSON';
{
  "workflow": {
    "status-values": {
      "Backlog": 0,
      "Blocked": 15,
      "To-Do": 0,
      "In Progress": 25,
      "Testing": 75,
      "Finished": 100,
      "Cancelled": 0,
      "Skipped": 100
    }
  }
}
JSON

sub make_fixture {
    my ($status) = @_;
    $status //= 'Backlog';
    my $dir = tempdir(CLEANUP => 1);
    write_file("$dir/implementation-guide/cwf-project.json", $CONFIG_JSON);

    my $wf = "$dir/test-file.md";
    write_file($wf, <<EOF);
# Test File

## Status
**Status**: $status
**Next Action**: /cwf-testing-exec
**Blockers**: None
EOF

    return ($dir, $wf);
}

sub slurp {
    return must_read_text($_[0]);
}

# One stream: stderr merged into stdout, as the old `2>&1` did.
sub run_script {
    my ($exit, $output) = run_cmd({ stderr => 'merge' }, $SCRIPT, @_);
    return ($exit, $output);
}

subtest 'TC-F1: successful update' => sub {
    my ($dir, $wf) = make_fixture('Backlog');
    chdir $dir or die "Cannot chdir: $!";

    my ($exit, $out) = run_script($wf, 'In Progress');
    is($exit, 0, 'exit 0 on success');
    like(slurp($wf), qr/\*\*Status\*\*: In Progress/, 'status updated in file');
};

subtest 'TC-F2: idempotent no-op' => sub {
    my ($dir, $wf) = make_fixture('Finished');
    chdir $dir or die "Cannot chdir: $!";

    my $before = slurp($wf);
    my ($exit, $out) = run_script($wf, 'Finished');
    is($exit, 0, 'exit 0 on no-op');
    is(slurp($wf), $before, 'file not modified');
};

subtest 'TC-F3: invalid status' => sub {
    my ($dir, $wf) = make_fixture('Backlog');
    chdir $dir or die "Cannot chdir: $!";

    my ($exit, $out) = run_script($wf, 'Done');
    is($exit, 1, 'exit 1 on invalid status');
    like($out, qr/Invalid status "Done"/, 'error mentions invalid value');
    like(slurp($wf), qr/\*\*Status\*\*: Backlog/, 'file unchanged');
};

subtest 'TC-F4: file not found' => sub {
    my ($dir, $wf) = make_fixture();
    chdir $dir or die "Cannot chdir: $!";

    my ($exit, $out) = run_script('/tmp/no-such-file-cwf-test.md', 'Finished');
    is($exit, 1, 'exit 1 on missing file');
    # A missing file used to reach "No **Status**: field found" — the parse
    # returning empty for a file it could not open. The write path now stats the
    # target before parsing it, so the diagnosis names the actual failure. The
    # message class changed deliberately; the old pin is the one that was wrong.
    like($out, qr/Cannot stat /, 'error reports the file could not be stat-ed');
    unlike($out, qr/No \*\*Status\*\*:/,
           'a missing file is not reported as a missing status field');
};

subtest 'TC-F5: missing arguments' => sub {
    my ($dir, $wf) = make_fixture();
    chdir $dir or die "Cannot chdir: $!";

    my ($exit_none, $out_none) = run_script();
    is($exit_none, 1, 'exit 1 with no args');
    like($out_none, qr/Usage:/, 'prints usage');

    my ($exit_one, $out_one) = run_script($wf);
    is($exit_one, 1, 'exit 1 with one arg');
    like($out_one, qr/Usage:/, 'prints usage');
};

chdir $FindBin::Bin or die;

done_testing();
