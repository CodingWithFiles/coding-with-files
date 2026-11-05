#!/usr/bin/env perl
#
# apply-artefacts-read-failures.t — cwf-apply-artefacts' reads that died before
# Task 303.1.2 (read_json_file, read_file_raw) still die, and the message names
# the file and why (NFR2).
#
# Isolation: a throwaway source root and target root.
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(write_file write_file_bytes run_cmd);
CWFTest::Fixtures::tap_utf8();

my $HELPER = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-apply-artefacts";

sub roots {
    my $tmp = tempdir(CLEANUP => 1);
    make_path("$tmp/src/.cwf", "$tmp/dst/.cwf");
    return ("$tmp/src", "$tmp/dst");
}

for my $case (['not JSON', "{not json\n", qr/cannot parse \S+install-manifest\.json: invalid-json \(/],
              ['not UTF-8', "{\"k\":\"\xff\"}\n", qr/cannot parse \S+install-manifest\.json: invalid-utf8 \(/]) {
    my ($name, $bytes, $re) = @$case;
    subtest "a source manifest that is $name dies naming it and why" => sub {
        my ($src, $dst) = roots();
        # Bytes: the cases include a manifest that is not UTF-8.
        write_file_bytes("$src/.cwf/install-manifest.json", $bytes);
        my ($exit, $out, $err) = run_cmd({}, $HELPER, $dst, $src);
        isnt($exit, 0, 'it fails');
        like($err, $re, 'the message names the file and why');
    };
}

subtest 'a target manifest that is a symlink dies naming it and why' => sub {
    my ($src, $dst) = roots();
    write_file("$src/.cwf/install-manifest.json", qq({"schema_version":1,"artefacts":[]}\n));
    write_file("$dst/elsewhere.json", qq({"schema_version":1,"artefacts":[]}\n));
    symlink("$dst/elsewhere.json", "$dst/.cwf/install-manifest.json") or die "symlink: $!";
    my ($exit, $out, $err) = run_cmd({}, $HELPER, $dst, $src);
    isnt($exit, 0, 'it fails');
    like($err, qr/cannot read \S+install-manifest\.json: symlink \(/, 'the message names the file and why');
};

done_testing();
