#!/usr/bin/env perl
# TC-12 decision placement (Corpus::place_decisions) and the seeded order.
use strict;
use warnings;
use utf8;
use FindBin;
use lib "$FindBin::Bin/lib", "$FindBin::Bin/../lib", "$FindBin::Bin/../../../../.cwf/lib";
use Test::More;
use Digest::SHA qw(sha256_hex);
use Analysis qw(seeded_order $NAME_RE);
use Corpus qw(place_decisions band_of in_scope_task);

my @rounds = map { { task => '302.6', phase => 'd', run_key => "k$_", round_idx => $_, round_limit => 3 } } 1 .. 5;
push @rounds, { task => '280', phase => 'f', run_key => 'z1', round_idx => 1, round_limit => 'none' };
my $d = sub { my ($t, $p, $seq, $k, $c) = @_; { task => $t, phase => $p, seq => $seq, run_key => $k, owner_choice => $c } };
my $placed = place_decisions([
    $d->('302.6', 'd', '001', 'k2', 'waived'),
    $d->('302.6', 'd', '002', '-', 're-review'),
    $d->('302.6', 'd', '003', '-', 're-review'),
    $d->('302.6', 'd', '004', '-', 're-review'),
    $d->('302.6', 'd', '005', '-', 're-review'),
    $d->('302.6', 'd', '006', 'k5', 're-review'),
    $d->('280', 'f', '001', '-', 're-review'),
], \@rounds);
is_deeply $placed->{"302.6\td\t001"}, [2, 'run-key'], 'a keyed record by its run key';
is_deeply $placed->{"302.6\td\t002"}, [3, 'inferred'], 'first key-less Re-review: limit + 1 - 1';
is_deeply $placed->{"302.6\td\t003"}, [4, 'inferred'], 'second: limit + 2 - 1';
is_deeply $placed->{"302.6\td\t005"}, ['-', '-'], 'an inferred round that does not exist is unplaced';
is_deeply $placed->{"302.6\td\t006"}, [5, 'run-key'], 'a keyed Re-review';
is_deeply $placed->{"280\tf\t001"}, ['-', '-'], 'no numeric limit and one round: unplaced';

# No numeric limit: 4 rounds, 2 Re-reviews then a Waive (an effective limit of 2).
my @r2 = map { { task => '302.5', phase => 'd', run_key => "n$_", round_idx => $_, round_limit => 'none' } } 1 .. 4;
my $end = place_decisions([ $d->('302.5', 'd', '001', '-', 're-review'), $d->('302.5', 'd', '002', '-', 're-review'),
                            $d->('302.5', 'd', '003', 'n4', 'waived') ], \@r2);
is_deeply $end->{"302.5\td\t001"}, [2, 'inferred-end'], 'first of 2 in 4 rounds: after round 4 - 2 + 1 - 1';
is_deeply $end->{"302.5\td\t002"}, [3, 'inferred-end'], 'second: after round 3';
is_deeply $end->{"302.5\td\t003"}, [4, 'run-key'], 'the Waive by its run key';

my @keys = qw(a b c d);
is_deeply [seeded_order('s', @keys)], [ sort { sha256_hex("s:$a") cmp sha256_hex("s:$b") } @keys ], 'sha256 order';
is_deeply [seeded_order('s', reverse @keys)], [seeded_order('s', @keys)], 'independent of input order';
is_deeply [map { band_of($_) } 1, 2, 3, 9], ['1', '2', '3+', '3+'], 'bands';
is_deeply [map { in_scope_task($_) ? 1 : 0 } '283', '303.5', '304', '283x', 'abc', '', undef],
    [1, 1, 0, 0, 0, 0, 0], 'in scope: a whole task number up to 303 only';
# Both collectors name a part or tool by this, so they label alike (best-practice-3).
is_deeply [map { /$NAME_RE/ ? 1 : 0 } 'web_search', 'server-tool', 'a b', 'x' x 65, ''],
    [1, 1, 0, 0, 0], 'a part or tool name: word characters and hyphens, 1-64';

done_testing;
