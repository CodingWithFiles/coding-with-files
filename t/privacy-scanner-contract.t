#!/usr/bin/env perl
#
# privacy-scanner-contract.t - the scanner contract CwF relies on (Task 317,
# c- "Scanner contract"; e- TC-1.1), run against cwf-privgrep and, when
# CWF_PRIVACY_CONTRACT_SCANNER names one, against an `external` scanner too.
# That is how an external scanner is checked: it must take `--config DIR` and
# `init` for this test to seed a term list and key.
#
# Fixture terms are synthetic; none is a real host, person or project.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/lib";
use lib "$FindBin::Bin/../.cwf/lib";
use JSON::PP ();
use CWFTest::Fixtures qw(run_cmd write_file must_read_text create_git_repo git_must isolate_git);
CWFTest::Fixtures::tap_utf8();

my $TERM = 'zzq-contract-host';
my @scanners = ("$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-privgrep");
push @scanners, $ENV{CWF_PRIVACY_CONTRACT_SCANNER} if $ENV{CWF_PRIVACY_CONTRACT_SCANNER};

isolate_git(tempdir(CLEANUP => 1));

sub fixture {
    my ($scanner) = @_;
    my $tmp  = tempdir(CLEANUP => 1);
    my $repo = create_git_repo($tmp, unborn => 1) or die "no git repository\n";
    my ($rc) = run_cmd({ chdir => $repo }, $scanner, '--config', "$tmp/cfg", 'init');
    die "init failed" if $rc;
    write_file("$tmp/cfg/terms", "# terms\n$TERM\tHOSTX\n");
    chmod 0600, "$tmp/cfg/terms";
    return ($tmp, $repo);
}

sub scan {
    my ($scanner, $tmp, $repo, $opt, @args) = @_;
    return run_cmd({ chdir => $repo, %{ $opt || {} } }, $scanner, '--config', "$tmp/cfg", @args);
}

sub no_term {
    my ($what, @text) = @_;
    unlike(join('', grep { defined } @text), qr/zzq.?contract.?host/i, "$what: no output holds the term");
}

sub findings_ok {
    my ($what, $out) = @_;
    my @f = map { JSON::PP->new->decode($_) } grep { length } split /^/, $out;
    ok(@f, "$what: at least one finding");
    for my $f (@f) {
        ok(exists $f->{$_}, "$what: field $_") for qw(path line rule label id kind place once);
        like($f->{place}, qr/\S/, "$what: place");
        like($f->{once} // $f->{path}, $f->{path} ? qr/\A\Q$f->{path}\E\z/ : qr/\A:message:[0-9a-f]{16}\z/,
             "$what: once names this place alone");
        like($f->{id}, qr/\A[0-9a-f]{16}\z/, "$what: id is 16 hex");
        like($f->{kind}, qr/\A(?:clear|ambiguous)\z/, "$what: kind");
    }
    return @f;
}

for my $scanner (@scanners) {
    subtest "contract: $scanner" => sub {
        my ($tmp, $repo) = fixture($scanner);
        my ($rc, $out, $err) = scan($scanner, $tmp, $repo, undef, 'version');
        is($rc, 0, 'version exits 0');
        like($out, qr/\A\S+ 3\.[0-9]+\.[0-9]+\n\z/, 'version prints the contract version 3.x');

        ($rc, $out, $err) = scan($scanner, $tmp, $repo, undef, 'rules');
        is($rc, 0, 'rules exits 0');
        like($out, qr{^core/private-term: }m, 'rules lists each rule, "<set>/<rule>: ..."');

        write_file("$repo/clean.txt", "nothing private here\n");
        git_must($repo, 'add', 'clean.txt');
        ($rc) = scan($scanner, $tmp, $repo, undef, '--json', 'staged');
        is($rc, 0, 'staged: clean is exit 0');

        write_file("$repo/leak.txt", "a $TERM here\nx${TERM}y\n");
        git_must($repo, 'add', 'leak.txt');
        ($rc, $out, $err) = scan($scanner, $tmp, $repo, undef, '--json', 'staged');
        is($rc, 1, 'staged: a finding is exit 1');
        my @f = findings_ok('staged', $out);
        no_term('staged', $out, $err);
        ok((grep { $_->{kind} eq 'clear' } @f), 'a whole-token term is clear');
        ok((grep { $_->{kind} eq 'ambiguous' } @f), 'an in-token term is ambiguous');

        write_file("$tmp/msg", "subject $TERM\n");
        ($rc, $out, $err) = scan($scanner, $tmp, $repo, undef, '--json', 'message', "$tmp/msg");
        is($rc, 1, 'message: exit 1');
        findings_ok('message', $out);
        no_term('message', $out, $err);

        ($rc, $out, $err) = scan($scanner, $tmp, $repo, { stdin => "leak.txt\0clean.txt\0" },
                                 '--json', 'files');
        is($rc, 1, 'files: exit 1');
        findings_ok('files', $out);
        no_term('files', $out, $err);

        ($rc, $out, $err) = scan($scanner, $tmp, $repo, { stdin => "leak.txt\0" }, '--json', 'places');
        is($rc, 1, 'places: exit 1');
        findings_ok('places', $out);
        no_term('places', $out, $err);

        ($rc, $out, $err) = scan($scanner, $tmp, $repo, undef, '--json', 'tree');
        is($rc, 1, 'tree: exit 1');
        git_must($repo, 'commit', '-q', '-m', 'seed');
        ($rc, $out, $err) = scan($scanner, $tmp, $repo, undef, '--json', 'history');
        is($rc, 1, 'history: exit 1');
        no_term('history', $out, $err);

        ($rc, $out, $err) = scan($scanner, $tmp, $repo, { stdin => "see $TERM and x${TERM}y\n" },
                                 'redact');
        is($rc, 0, 'redact exits 0');
        is($out, "see HOSTX and x${TERM}y\n",
           'redact replaces the whole-token match with its label and leaves the in-token one');

        ($rc, $out, $err) = scan($scanner, $tmp, $repo, undef, '--json', 'nonsense');
        is($rc, 2, 'an unknown mode is a fault, exit 2');
    };
}

done_testing();
