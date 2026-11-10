#!/usr/bin/env perl
# TC-1 TSV writer, TC-2 fatal threshold, TC-3 falsy die, TC-4 --out bound.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use File::Spec;
use CWF::IO qw(capture_cmd);
use Analysis qw(tsv_text fmt_num guarded analysis_dir);
use T304 qw(scratch run_script);

binmode Test::More->builder->$_, ':encoding(UTF-8)' for qw(output failure_output);

subtest 'TC-1 TSV writer' => sub {
    my ($text, $rej) = tsv_text([qw(k n note)],
        [[ 'b', fmt_num(2/3), 'ok' ], [ 'a', fmt_num(1), 'fine' ], [ 'c', '1', "tab\there" ],
         [ 'd', '1', "bidi\x{202E}x" ]],
        keys => 1, free => ['note']);
    is $text, "k\tn\tnote\na\t1.0000\tfine\nb\t0.6667\tok\n", 'sorted on key, fixed number format';
    is_deeply [ map { $_->[1] } @$rej ], [ 'field-invalid:note', 'field-invalid:note' ],
        'tab and bidi cells are rejected by column';
};

my $thr = File::Spec->catfile($FindBin::Bin, 'bin', 'threshold-run');
sub thr {
    my ($dir, @a) = @_;
    my ($out, $code) = capture_cmd({ stderr => 'merge' }, $thr, "$dir", @a);
    return ($code, $out);
}

subtest 'TC-2 fatal threshold' => sub {
    for my $case ([100, 11, 'unparsed', 1], [100, 10, 'unparsed', 0],
                  [100, 4, 'library-croak', 1], [100, 3, 'library-croak', 0]) {
        my $dir = scratch();
        my ($code, $out) = thr($dir, @$case[0 .. 2]);
        my $label = "$case->[1] of $case->[0] $case->[2]";
        is $code, $case->[3], "$label: exit $case->[3]";
        ok -e "$dir/threshold.errors.tsv", "$label: errors file written";
        if ($case->[3]) {
            like $out, qr/^\[304\] ERROR:/m, "$label: [304] ERROR line";
            ok !-e "$dir/data.tsv", "$label: no data file";
        } else {
            ok -e "$dir/data.tsv", "$label: data file written";
        }
    }
};

subtest 'TC-3 falsy die' => sub {
    my ($ok0) = guarded(sub { die 0 });
    my ($ok1) = guarded(sub { local $@ = ''; die '' });
    is $ok0, 0, 'die with 0 is a failure';
    is $ok1, 0, 'die with an empty message is a failure';
    my ($ok2, $v) = guarded(sub { 0 });
    is_deeply [$ok2, $v], [1, 0], 'a falsy return is a success';
};

subtest 'TC-4 --out bound' => sub {
    my $dir = scratch();
    my $outside = File::Temp->newdir('t304-out-XXXXXX', TMPDIR => 1, CLEANUP => 1);
    symlink "$outside", "$dir/link" or die "symlink: $!";
    for my $out ("$outside", '../../x', "$dir/link/sub") {
        my ($code, $text) = run_script('list-refs', "--out=$out");
        is $code, 1, "refused: $out";
        like $text, qr/^\[304\] ERROR: --out/m, 'with a [304] ERROR line';
    }
    opendir my $dh, "$outside" or die;
    is scalar(grep { !/\A\.\.?\z/ } readdir $dh), 0, 'nothing written outside';
};

done_testing;
