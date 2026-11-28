#!/usr/bin/env perl
# CWF::Upstream's fixed sets and parsers (Task 309, d- Step 2.2). The path
# pairs are pinned to the two other places that name them; the install-record
# parser and the ref predicate are tested directly on fixtures, and every drift
# from cwf-manage's own readers fails safe (c- D5).
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(read_file);
use CWF::Upstream qw(parse_install_record ref_ok source_pairs source_of never_set_aside);
CWFTest::Fixtures::tap_utf8();

my $root = "$FindBin::Bin/..";

subtest 'source_pairs equals CWF_PAIRS in install.bash' => sub {
    my $bash = read_file("$root/scripts/install.bash");
    my ($list) = $bash =~ /^readonly CWF_PAIRS=\(\s*(.*?)\)/ms or return fail('CWF_PAIRS not found');
    my @bash = map { [split /:/, $_, 2] } $list =~ /"([^"]+)"/g;
    is_deeply([source_pairs()], \@bash, 'same pairs, same order');
};

subtest 'dests, and the cwf-manage clean-tree pathspec' => sub {
    is_deeply([ CWF::Upstream::dests() ], [ map { $_->[1] } source_pairs() ],
              'dests are the destinations of source_pairs, in order');
    my $manage = read_file("$root/.cwf/scripts/cwf-manage");
    like($manage, qr/^sub dirty_records \{.*?'--', CWF::Upstream::dests\(\)\);/ms,
         'dirty_records passes dests()');
};

subtest 'source_of, never_set_aside' => sub {
    is(source_of('.cwf-skills/cwf-x/SKILL.md'), '.claude/skills/cwf-x/SKILL.md', 'skills map');
    is(source_of('.cwf/lib/CWF/Common.pm'), '.cwf/lib/CWF/Common.pm', '.cwf maps to itself');
    is(source_of('.cwfx/a'), undef, 'a prefix lookalike is not owned');
    is(source_of('.cwf'), undef, 'the directory name itself is not a file under it');
    is(source_of('.claude/settings.json'), undef, '.claude/ is the adopter\'s');
    is(source_of('.githooks/pre-commit'), undef, '.githooks/ is the adopter\'s');
    ok(never_set_aside($_), $_)
        for '.cwf/version', '.cwf/security/script-hashes.json', '.cwf/install-manifest.json';
    ok(!never_set_aside('.cwf/scripts/cwf-manage'), 'an ordinary file may be set aside');
};

subtest 'parse_install_record' => sub {
    my $sha = 'a' x 40;
    my $good = "cwf_version=v2.0.308\ncwf_method=read-tree\ncwf_ref=v2.0.308\ncwf_sha=$sha\n";
    is({ parse_install_record($good) }->{cwf_sha}, $sha, 'a written record');
    is({ parse_install_record("\n$good\n") }->{cwf_sha}, $sha, 'blank lines skipped');
    is({ parse_install_record("cwf_x=a=b\n") }->{cwf_x}, 'a=b', 'value keeps its own =');
    is_deeply({ parse_install_record("# note\n$good") }, {}, 'a comment line: unreadable');
    is_deeply({ parse_install_record("$good cwf_sha=$sha\n") }, {}, 'a stray line: unreadable');
    is_deeply({ parse_install_record("$good" . "cwf_sha=$sha\n") }, {}, 'a key twice: unreadable');
    ok(!exists { parse_install_record("cwf_version=v0.2.1\n") }->{cwf_sha},
       'a pre-install file has no cwf_sha');
    is_deeply({ parse_install_record(undef) }, {}, 'undef: empty');
    # The 40-hex rule is classify's, so these parse and are refused there.
    is({ parse_install_record("cwf_sha=" . uc($sha) . "\n") }->{cwf_sha}, uc $sha, 'upper case parses');
    is({ parse_install_record("cwf_sha=abc\n") }->{cwf_sha}, 'abc', 'short hex parses');
};

subtest 'ref_ok' => sub {
    ok(ref_ok($_), "accepts $_") for 'v2.0.308', 'v0.0.1', 'v10.20.300';
    ok(!ref_ok($_), 'refuses ' . (defined $_ ? "'$_'" : 'undef'))
        for 'main', 'feature/x-1', 'a' x 40, 'v2.0', 'v2.0.308-rc1', 'v1.2.3/owner-verified',
            "v1.2.3\n", 'latest', '-x', 'a/../b', '..', 'a b', "a\nb", 'a;b', '', undef;
};

done_testing();
