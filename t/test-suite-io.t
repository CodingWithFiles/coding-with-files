#!/usr/bin/env perl
# The suite checks its own IO (Task 303.1.4, FR1): the product scanner walks t/
# too, with the t/ exemption table merged in, and every file in t/ is Perl-shaped,
# declares `use utf8;`, and (each .t) calls tap_utf8().
#
# White-box on purpose: the `local` overrides of @IO_ROOTS and %IO_BYTES_EXEMPT,
# and _mask_literals, are scanner internals. The product must not know t/
# exists (validate stays as it was), so the suite reaches in rather than the
# scanner reaching out.
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWF::IO ();
use CWF::Validate::PerlConventions ();
use CWFTest::Fixtures qw(tap_utf8 write_file run_cmd_bytes repo_root mode_guard);
use CWFTest::IOExempt ();

tap_utf8();

my $ROOT = repo_root();
my $IOEXEMPT = 't/lib/CWFTest/IOExempt.pm';

# The scanner over $root with t/ added to its roots and %$exempt merged into the
# product table. Returns the roots it walked and its violations.
sub scan {
    my ($root, $exempt, %o) = @_;
    no warnings 'once';
    local @CWF::Validate::PerlConventions::IO_ROOTS =
        (@CWF::Validate::PerlConventions::IO_ROOTS, 't');
    local %CWF::Validate::PerlConventions::IO_BYTES_EXEMPT =
        (($o{no_product} ? () : %CWF::Validate::PerlConventions::IO_BYTES_EXEMPT), %$exempt);
    local %CWF::Validate::PerlConventions::GIT_Z_CALL_EXEMPT = ()
        if $o{no_product};
    return ([@CWF::Validate::PerlConventions::IO_ROOTS],
            [CWF::Validate::PerlConventions::validate($root)]);
}

# The violations a t/ check fails on: all of them except init_script on a t/
# path (a TAP test calls tap_utf8 instead; see perl.md).
sub failing { return grep { !($_->{field} eq 'init_script' && $_->{file} =~ m{\At/}) } @_ }

# The file checks. Each takes ($root, @rel) and returns "rel: why" lines.
# (a) Perl-shaped: the scanner's own _is_perl, so nothing in t/ escapes it by
# not looking like Perl.
sub not_perl_shaped {
    my ($root, @rel) = @_;
    return map { "$_: neither a perl shebang nor a package line" }
           grep { my $s = src($root, $_); !defined $s
                  || !CWF::Validate::PerlConventions::_is_perl($s) } @rel;
}

# (b) every .t calls tap_utf8( in code; (c) every file declares use utf8; in
# code. Both read the text _check_init_script reads: comments, POD and literal
# contents blanked.
sub missing_in_code {
    my ($root, $re, $what, @rel) = @_;
    my @bad;
    for my $rel (@rel) {
        my $s = src($root, $rel);
        next unless defined $s;    # reported by not_perl_shaped / unreadable
        my $scan = CWF::Validate::PerlConventions::_mask_literals($s)->{scan};
        push @bad, "$rel: no $what in code" unless $scan =~ $re;
    }
    return @bad;
}

sub src {
    my ($root, $rel) = @_;
    my ($s) = CWF::IO::read_bytes("$root/$rel");
    return $s;
}

sub file_checks {
    my ($root, @rel) = @_;
    my @perl = grep { m{\At/[^/]+\z} || m{\At/lib/} } @rel;
    return (not_perl_shaped($root, @perl),
            missing_in_code($root, qr/\btap_utf8\s*\(/, 'tap_utf8()', grep { /\.t\z/ } @perl),
            missing_in_code($root, qr/^use\s+utf8\s*;/m, 'use utf8;', @perl));
}

subtest 'the live tree: t/ passes the scanner and the file checks' => sub {
    my ($roots, $v) = scan($ROOT, \%CWFTest::IOExempt::EXEMPT);
    ok((grep { $_ eq 't' } @$roots), 't is among the roots walked');
    my @off = grep { !m{\At/} } sort keys %CWFTest::IOExempt::EXEMPT;
    is_deeply(\@off, [], "every $IOEXEMPT key is under t/");
    my @bad = failing(@$v);
    is_deeply([map { "$_->{file}: $_->{field}: $_->{actual}" } @bad], [], 'no violation')
        or diag join "\n", map { "$_->{file}: $_->{field}: $_->{actual}" } @bad;
    diag "a t/ violation is fixed in the test, or exempted with its reason in $IOEXEMPT"
        if grep { $_->{file} =~ m{\At/} } @bad;

    # Bytes: paths are names on disk, as the scanner's own walk takes them.
    my ($rc, $ls) = run_cmd_bytes({ chdir => $ROOT }, 'git', 'ls-files', '-z', '--', 't/');
    is($rc, 0, 'git ls-files ran');
    my @rel = grep { length } split /\0/, $ls // '';
    cmp_ok(scalar @rel, '>', 0, 'and listed files under t/');
    is_deeply([file_checks($ROOT, @rel)], [], 'every t/ file is Perl-shaped, declares use utf8, and each .t calls tap_utf8');
};

subtest 'seeded failures' => sub {
    my $root = tempdir(CLEANUP => 1);
    my $head = "#!/usr/bin/env perl\nuse strict;\nuse warnings;\nuse utf8;\n";
    my %seed = (
        't/raw.t'        => $head . "tap_utf8();\nopen(my \$fh, '<', 'f');\n",
        't/lib/X.pm'     => "package X;\nuse strict;\nuse warnings;\nuse utf8;\nopen(my \$fh, '<', 'f');\n1;\n",
        't/lib/notes'    => "just words\n",
        't/no-tap.t'     => $head . "1;\n",
        't/tap-comment.t'=> $head . "# tap_utf8();\n1;\n",
        't/no-utf8.t'    => "#!/usr/bin/env perl\nuse strict;\nuse warnings;\ntap_utf8();\n",
        't/utf8-comment.t' => "#!/usr/bin/env perl\nuse strict;\nuse warnings;\n# use utf8;\ntap_utf8();\n",
        't/exempted.t'   => $head . "tap_utf8();\n",
    );
    write_file("$root/$_", $seed{$_}) for keys %seed;
    my %exempt = ('t/exempted.t' => [ { sub => '', call => qr/\Aopen\(my \$fh, '<', 'gone'\)\z/ } ]);

    my (undef, $v) = scan($root, \%exempt, no_product => 1);
    my %got = map { ("$_->{file} $_->{field}" => 1) } failing(@$v);
    ok($got{'t/raw.t io_boundary'}, 'a raw open in a .t fails');
    ok($got{'t/lib/X.pm io_boundary'}, 'a raw open in a t/lib module fails');
    ok($got{'t/exempted.t exemption_unused'}, 'an entry naming a deleted call is exemption_unused');

    my @f = file_checks($root, sort keys %seed);
    my %why = map { /\A(\S+): (.*)\z/ ? ("$1 $2" => 1) : () } @f;
    ok($why{'t/lib/notes neither a perl shebang nor a package line'}, 'a t/lib file that is not Perl fails');
    ok($why{'t/no-tap.t no tap_utf8() in code'}, 'a .t without tap_utf8 fails');
    ok($why{'t/tap-comment.t no tap_utf8() in code'}, 'and with it only in a comment');
    ok($why{'t/no-utf8.t no use utf8; in code'}, 'a t/ file without use utf8 fails');
    ok($why{'t/utf8-comment.t no use utf8; in code'}, 'and with it only in a comment');
    ok(!$why{'t/raw.t no tap_utf8() in code'} && !$why{'t/raw.t no use utf8; in code'},
       'a file with both passes the file checks');

    SKIP: {
        skip 'root reads a 0000 file', 1 if $> == 0;
        write_file("$root/t/locked.t", $head . "tap_utf8();\n");
        my $guard = mode_guard("$root/t/locked.t");
        chmod 0000, "$root/t/locked.t" or die "chmod: $!";
        my (undef, $v2) = scan($root, \%exempt, no_product => 1);
        ok((grep { $_->{file} eq 't/locked.t' && $_->{field} eq 'unreadable' } @$v2),
           'an unreadable t/ file is unreadable, never a pass');
    }
};

done_testing;
