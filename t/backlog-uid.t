#!/usr/bin/env perl
#
# backlog-uid.t — The backlog UID primitives in CWF::Backlog (Task 301, D1–D3):
# the grammar, the mint, the retired-block enumerator and the UID index.
#
use strict;
use warnings;
use utf8;
use Test::More;
use FindBin;
use File::Spec;
use lib File::Spec->catdir($FindBin::Bin, '..', '.cwf', 'lib');
use lib File::Spec->catdir($FindBin::Bin, 'lib');

use CWF::Backlog qw(
    parse_tree_string mint_uid uid_index retired_blocks $UID_RE $UID_COMMENT_RE
);
use CWF::IO ();
use CWFTest::Fixtures ();
CWFTest::Fixtures::tap_utf8();

sub cl_tree { my ($t) = parse_tree_string(CWF::IO::encode_text($_[0]), 'changelog', 'CHANGELOG.md'); $t }
sub bl_tree { my ($t) = parse_tree_string(CWF::IO::encode_text($_[0]), 'backlog',   'BACKLOG.md');   $t }

my $B = 'A' x 22;

subtest 'TC-4: the mint is pinned to an independently computed vector' => sub {
    plan tests => 2;
    # Computed with coreutils, not with the code under test:
    #   printf '%s' "$title" | sha256sum | cut -c1-32 | xxd -r -p | base64 \
    #     | tr '+/' '-_' | tr -d '='
    is(mint_uid('Expand backlog-manager modify beyond --priority', {}), 'Jf1CqkEnnzcFIi1ZluX7vg',
       'an ASCII title');
    is(mint_uid('Café — naïve', {}), 'E3JVLx1KDYeJhyCJQGeD1g',
       'a non-ASCII title hashes its UTF-8 bytes, unnormalised');
};

subtest 'the grammar: $UID_RE' => sub {
    my @ok  = ($B, "$B-2", "$B-9", "$B-10", "$B-123", 'abc_-' . ('z' x 17));
    my @bad = ('A' x 21, 'A' x 23, "$B-1", "$B-0", "$B-02", "$B-", "$B\n", "$B ",
               ('A' x 21) . '+', ('A' x 21) . '=', '');
    ok($_ =~ $UID_RE, "accepts '$_'")                 for @ok;
    ok($_ !~ $UID_RE, 'refuses ' . (s/\n/\\n/r))      for @bad;
    done_testing();
};

subtest 'mint_uid: bare first, then the lowest free suffix, recorded' => sub {
    plan tests => 5;
    my %taken;
    my $u1 = mint_uid('X', \%taken);
    unlike($u1, qr/-\d+\z/, 'the first is bare');
    is(mint_uid('X', \%taken), "$u1-2", 'then -2');
    is(mint_uid('X', \%taken), "$u1-3", 'then -3');
    ok(exists $taken{$u1} && exists $taken{"$u1-3"}, 'each result is recorded');
    my %gap = ($u1 => 1, "$u1-3" => 1);
    is(mint_uid('X', \%gap), "$u1-2", 'a free lower suffix is taken first');
};

subtest '$UID_COMMENT_RE: lenient, and not an ordinary comment' => sub {
    my @match = ("<!-- UID: $B -->", "<!--UID:$B-->", "<!-- uid : x -->", "<!--\tUid:\tx -->",
                 "text <!-- UID: x");
    my @miss  = ('<!-- Note: retired early -->', '<!-- UIDS: x -->', 'UID: x', '<!-- see UID: x -->');
    ok($_ =~ $UID_COMMENT_RE, "matches '$_'")  for @match;
    ok($_ !~ $UID_COMMENT_RE, "misses '$_'")   for @miss;
    done_testing();
};

my $CL = <<"END";
# Changelog

## Task 2: Two

### Status: Complete
### Impact: x

### Changes
#### Not a block (not under Retired Backlog Items)

### Retired Backlog Items

#### First

<!-- UID: $B -->

body
```
#### fenced, not a block
<!-- UID: fenced -->
```

#### Second

text
<!-- UID: $B-2 -->

#### Third

<!--uid:x-->
END

subtest 'retired_blocks: fence-aware, inside the subsection only, UID in first position' => sub {
    plan tests => 7;
    my $t = cl_tree($CL);
    my @b = @{ retired_blocks($t) };
    is_deeply([ map { $_->{title} } @b ], ['First', 'Second', 'Third'],
              'fenced and out-of-subsection #### are not blocks');
    is($b[0]{uid}, $B, 'a first-position comment is the UID');
    ok($b[0]{uid_ok}, 'and canonical');
    ok(!defined $b[1]{uid}, 'a comment after body text is not the UID');
    is_deeply([ scalar @{ $b[1]{extra_uid_idx} } ], [1], 'it is recorded as misplaced');
    is($b[2]{uid}, 'x', 'a variant form is still read (so the index sees it)');
    ok(!$b[2]{uid_ok}, 'but is not canonical');
};

subtest 'uid_index: both files, duplicates counted' => sub {
    plan tests => 4;
    my $bl = bl_tree("# B\n\n## Task: A\n\n### UID: $B\n### Task-Type: chore\n### Priority: Low\n\nx\n\n"
                   . "## Task: C\n\n### Uid: y\n### Task-Type: chore\n### Priority: Low\n\nx\n");
    my $idx = uid_index($bl, cl_tree($CL));
    is(scalar @{ $idx->{$B} }, 2, 'a UID in both files is counted twice');
    is_deeply([ sort map { $_->{file} } @{ $idx->{$B} } ], ['backlog', 'changelog'], 'one per file');
    is($idx->{$B}[1]{task_num}, '2', 'a retired occurrence names its task');
    ok(exists $idx->{y}, 'a misspelt UID key is still indexed');
};

done_testing();
