#!/usr/bin/env perl
#
# cwf-version-seed.t - the fresh-install seed of versioning.major_minor (Task 311)
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use JSON::PP;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures ();
use CWF::Validate::Config ();

CWFTest::Fixtures::tap_utf8();
plan skip_all => 'git not available' unless CWFTest::Fixtures::have_git();

my $SEED = "$FindBin::Bin/../.cwf/scripts/command-helpers/cwf-version-seed";
my $CFG  = 'implementation-guide/cwf-project.json';
my $BASE = '{"supported-task-types":["feature","bugfix","hotfix","chore","discovery"]}';

sub git_in {
    my ($dir, @a) = @_;
    my ($rc, undef, $err) = CWFTest::Fixtures::run_cmd({ chdir => $dir }, 'git', @a);
    $rc == 0 or die "git @a: $err";
}

# A repo with one commit, the given tags, and the given config (undef: none).
sub repo {
    my ($config, @tags) = @_;
    my $dir = CWFTest::Fixtures::create_git_repo(tempdir(CLEANUP => 1)) or die 'create_git_repo failed';
    git_in($dir, 'tag', $_) for @tags;
    CWFTest::Fixtures::write_file("$dir/$CFG", $config) if defined $config;
    return $dir;
}

sub seed {
    my ($dir, @a) = @_;
    my ($rc, $out, $err) = CWFTest::Fixtures::run_cmd({ chdir => $dir }, $SEED, @a);
    return ($rc, $out, $err);
}

sub mm_of { JSON::PP->new->decode(CWFTest::Fixtures::must_read_text("$_[0]/$CFG"))->{versioning}{major_minor} }

subtest 'TC-5 (AC5): the next minor after the highest release tag' => sub {
    my $d = repo($BASE, qw(v3.2.7 v3.10.0 v3.9.4 v3.2.7-rc1));
    my ($rc, $out) = seed($d, '--fresh');
    is($rc, 0, 'exit 0');
    is($out, "versioning.major_minor: v3.11 (next minor after v3.10.0)\n", 'the line');
    is(mm_of($d), 'v3.11', 'written');
    my @v = grep { $_->{field} =~ /^versioning/ } CWF::Validate::Config::validate($d);
    is(scalar @v, 0, 'validate reports no versioning violation');
};

subtest 'TC-5: no candidate tag seeds v0.1' => sub {
    for my $tags (['release-1'], ['v1.0.1234567890'], []) {
        my $d = repo($BASE, @$tags);
        my ($rc, $out) = seed($d, '--fresh');
        is($rc, 0, "@$tags: exit 0");
        is($out, "versioning.major_minor: v0.1 (no release tags found; check this if the clone is shallow)\n",
           "@$tags: v0.1 with the shallow-clone note");
        is(mm_of($d), 'v0.1', "@$tags: written");
    }
};

subtest 'TC-5: a git failure seeds v0.1 and says so' => sub {
    # A git on PATH that fails for-each-ref only: discovery still works, the tag
    # listing does not. Breaking a real repo cannot do this — every corruption
    # that fails for-each-ref fails discovery first.
    my $d = repo($BASE, 'v4.1.2');
    my ($real) = grep { -x } map { "$_/git" } split /:/, $ENV{PATH};
    my $shim = tempdir(CLEANUP => 1);
    CWFTest::Fixtures::write_file("$shim/git",
        "#!/bin/sh\nfor a; do [ \"\$a\" = for-each-ref ] && exit 3; done\nexec '$real' \"\$@\"\n", 0700);
    my ($rc, $out, $err);
    { local $ENV{PATH} = "$shim:$ENV{PATH}"; ($rc, $out, $err) = seed($d, '--fresh') }
    is($rc, 0, 'exit 0');
    is($out, "versioning.major_minor: v0.1 (tags could not be read; check this value)\n", 'the line');
    like($err, qr/warning: cannot list tags \(git for-each-ref exited 3\)/, 'warned on stderr');
    is(mm_of($d), 'v0.1', 'v0.1 written');
};

subtest 'TC-5a (AC5a): an existing config is never reseeded' => sub {
    my $d = repo('{"versioning":{"major_minor":"v2.0","main_branch":"trunk"}}', 'v2.0.1');
    my $before = CWFTest::Fixtures::must_read_bytes("$d/$CFG");
    for my $a ([], ['--fresh']) {
        my ($rc, $out) = seed($d, @$a);
        is($rc, 0, "@$a: exit 0");
        is($out, "versioning: kept existing\n", "@$a: kept");
        is(CWFTest::Fixtures::must_read_bytes("$d/$CFG"), $before, "@$a: byte-identical");
    }
    # A present block with no usable major_minor is not called kept (robustness-1, f- r1).
    my $fix = 'set it to a value like "v1.0"';
    my %why = ('{"versioning":{"main_branch":"trunk"}}' => "versioning.major_minor missing; $fix",
               '{"versioning":{"major_minor":"1.0"}}' =>
                   "versioning.major_minor malformed: '1.0' is not vMAJOR.MINOR; $fix");
    for my $json (sort keys %why) {
        $d = repo($json, 'v2.0.1');
        my ($rc, $out) = seed($d, '--fresh');
        is($rc, 0, "$json: exit 0");
        is($out, "versioning: present but unusable; not seeding: $CFG: $why{$json}\n",
           "$json: names the case and its fix");
        is(CWFTest::Fixtures::must_read_text("$d/$CFG"), $json, "$json: no write");
    }
    # A JSON null block is absent, as major_minor_problem says (best-practice-1, f- r3).
    $d = repo('{"versioning":null}', 'v2.0.1');
    my ($nrc, $nout) = seed($d, '--fresh');
    is($nrc, 0, 'null block: exit 0');
    is($nout, "versioning.major_minor: v2.1 (next minor after v2.0.1)\n", 'null block: seeded as absent');
    is(mm_of($d), 'v2.1', 'null block: written');
    $d = repo($BASE, 'v2.0.1');
    $before = CWFTest::Fixtures::must_read_bytes("$d/$CFG");
    my ($rc, $out) = seed($d);
    is($rc, 0, 'absent, no --fresh: exit 0');
    like($out, qr/\Aversioning: absent on an existing config; not seeding\. Run cwf-version-seed --fresh/,
         'names the recovery');
    is(CWFTest::Fixtures::must_read_bytes("$d/$CFG"), $before, 'byte-identical');
    my @v = grep { $_->{field} =~ /^versioning/ } CWF::Validate::Config::validate($d);
    is_deeply([map { $_->{field} } @v], ['versioning.major_minor'], 'validate reports only FR1');
};

subtest 'TC-5c: failure paths' => sub {
    my $d = repo($BASE);
    my ($rc, $out) = seed($d, '--help');
    is($rc, 0, '--help exits 0');
    like($out, qr/\AUsage: cwf-version-seed/, 'and prints usage');
    my $err;
    ($rc, $out, $err) = seed($d, '--bogus');
    is($rc, 1, 'unknown argument exits 1');
    like($err, qr/unknown argument: --bogus.*Usage/s, 'with usage');

    my $nr = tempdir(CLEANUP => 1);
    {
        local $ENV{GIT_CEILING_DIRECTORIES} = File::Basename::dirname($nr);
        ($rc, $out, $err) = seed($nr, '--fresh');
    }
    is($rc, 1, 'outside a repo: exit 1') or diag $err;
    is($err, "cwf-version-seed: not inside a git repository\n", 'the exact refusal line');

    ($rc, $out, $err) = seed(repo(undef), '--fresh');
    is($rc, 1, 'no config: exit 1');
    like($err, qr/run \/cwf-init first/, 'and names the fix');

    for my $c (["{ SECRET\n", 'is not valid JSON'], ['["SECRET"]', 'is not a JSON object']) {
        my $u = repo($c->[0]);
        ($rc, $out, $err) = seed($u, '--fresh');
        is($rc, 1, "$c->[1]: exit 1");
        like($err, qr/\Q$c->[1]\E/, "$c->[1]: the phrase");
        unlike($err, qr/SECRET/, "$c->[1]: no config bytes");
        is(CWFTest::Fixtures::must_read_text("$u/$CFG"), $c->[0], "$c->[1]: no write");
    }

  SKIP: {
        my $ro = repo($BASE);
        chmod 0400, "$ro/$CFG";
        skip 'file stays writable (running as root)', 4 if -w "$ro/$CFG";
        ($rc, $out, $err) = seed($ro, '--fresh');
        is($rc, 1, 'read-only config: exit 1');
        like($err, qr/not writable/, 'a message on stderr');
        unlike($out, qr/versioning\.major_minor:/, 'no success line');
        is(CWFTest::Fixtures::must_read_text("$ro/$CFG"), $BASE, 'bytes unchanged');
    }
};

# Registration itself is t/validate-security-coverage.t TC-C1's; only the mode is ours.
subtest 'TC-5: the manifest records the helper owner-only' => sub {
    my $m = JSON::PP->new->decode(CWFTest::Fixtures::must_read_text(
        "$FindBin::Bin/../.cwf/security/script-hashes.json"));
    my ($e) = grep { ref $_ eq 'HASH' && ($_->{path} // '') eq '.cwf/scripts/command-helpers/cwf-version-seed' }
              map { values %$_ } grep { ref $_ eq 'HASH' } values %$m;
    is($e && $e->{permissions}, '0500', 'mode 0500');
};

done_testing();
