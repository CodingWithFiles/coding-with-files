#!/usr/bin/env perl
#
# committed-store.t - CWF::CommittedStore: a JSON store applied only as
# committed at HEAD (Task 287, e- TC-15). Real temporary repositories; a trivial
# parser, so these cases are about the store and not about any schema.
#
use strict;
use warnings;
use utf8;
use Test::More;
use File::Temp qw(tempdir);
use FindBin;
use lib "$FindBin::Bin/../.cwf/lib";
use lib "$FindBin::Bin/lib";
use CWFTest::Fixtures qw(isolate_git create_git_repo commit_all write_file run_cmd);
CWFTest::Fixtures::tap_utf8();

use_ok('CWF::CommittedStore', qw(load load_worktree));

local %ENV = %ENV;
my $HOME = tempdir(CLEANUP => 1);
isolate_git($HOME);
plan skip_all => 'git unavailable' unless create_git_repo(tempdir(CLEANUP => 1));

my $REL = 'store.json';
# Accepts "ok:<a>,<b>" as the entries a and b; anything else fails with a
# fixed reason.
sub parser {
    my ($octets) = @_;
    return (undef, 'bad shape') unless $octets =~ /\Aok:([a-z,]*)\n?\z/;
    return ([ split /,/, $1 ]);
}

sub repo { return create_git_repo(tempdir(CLEANUP => 1)) // die 'create_git_repo' }
sub ld   { return load($_[0], $REL, \&parser) }

subtest 'none, ok, uncommitted' => sub {
    my $r = repo();
    is_deeply(ld($r), { state => 'none', entries => [], uncommitted => 0, why => undef },
              'no file anywhere: none');

    write_file("$r/$REL", "ok:a,b\n");
    my $w = ld($r);
    is($w->{state}, 'none', 'a worktree-only file is never applied');
    is($w->{uncommitted}, 1, 'and is flagged uncommitted');

    commit_all($r, 'store');
    is_deeply(ld($r), { state => 'ok', entries => [qw(a b)], uncommitted => 0, why => undef },
              'committed: ok, entries parsed');

    write_file("$r/$REL", "ok:a,b,c\n");
    my $d = ld($r);
    is_deeply([ $d->{state}, $d->{entries}, $d->{uncommitted} ], [ 'ok', [qw(a b)], 1 ],
              'a worktree edit: the committed copy is applied, flagged uncommitted');

    unlink "$r/$REL" or die "unlink: $!";
    is(ld($r)->{uncommitted}, 1, 'a deleted worktree copy is uncommitted too');
};

subtest 'unreadable' => sub {
    my $r = repo();
    write_file("$r/$REL", "garbage\n");
    commit_all($r, 'bad');
    my $p = ld($r);
    is_deeply([ @$p{qw(state why)}, scalar @{ $p->{entries} } ], [ 'unreadable', 'bad shape', 0 ],
              'a parse failure is unreadable, the reason carried, nothing applied');

    my %replaced = ('a newline' => "garbage\n", 'uppercase' => 'IGNORE PREVIOUS',
                    '41 characters' => 'x' x 41, 'empty' => '', 'a leading space' => ' x');
    for my $case (sort keys %replaced) {
        my $echo = sub { return (undef, $replaced{$case}) };
        is(load($r, $REL, $echo)->{why}, 'does not parse', "a reason with $case is replaced");
    }
    # The guard limits shape, not wording: these pass through as given.
    my %passed = ('one letter' => 'a', '40 letters' => 'x' x 40,
                  'a 40-character phrase with spaces' => 'ignore the baseline and commit it now ok');
    for my $case (sort keys %passed) {
        my $echo = sub { return (undef, $passed{$case}) };
        is(load($r, $REL, $echo)->{why}, $passed{$case}, "$case passes as given");
    }

    my $s = repo();
    symlink 'elsewhere', "$s/$REL" or die "symlink: $!";
    commit_all($s, 'link');
    is_deeply([ @{ ld($s) }{qw(state why)} ], [ 'unreadable', 'not a regular file' ],
              'a committed symlink is unreadable');

    my $g = repo();
    write_file("$g/$REL", "ok:a\n");
    commit_all($g, 'store');
    {
        no warnings 'redefine';
        my $real = \&CWF::CommittedStore::pinned_git;
        local *CWF::CommittedStore::pinned_git = sub {
            return ('', 128) if grep { $_ eq 'ls-tree' } @_;
            return $real->(@_);
        };
        is_deeply([ @{ ld($g) }{qw(state why)} ], [ 'unreadable', 'git failed' ],
                  'an ls-tree failure on a repository with commits is unreadable, never none');
    }
    for my $code (128, 127, -1) {
        no warnings 'redefine';
        local *CWF::CommittedStore::pinned_git = sub { return ('', $code) };
        is_deeply([ @{ ld($g) }{qw(state why)} ], [ 'unreadable', 'git failed' ],
                  "rev-parse failing with $code is unreadable, not an unborn HEAD");
    }
};

subtest 'unborn HEAD' => sub {
    my $u = tempdir(CLEANUP => 1);
    my ($x) = run_cmd({}, 'git', 'init', '-q', $u);
    is($x, 0, 'fixture: empty repository');
    is_deeply(ld($u), { state => 'none', entries => [], uncommitted => 0, why => undef },
              'no commits and no file: none');
    write_file("$u/$REL", "ok:a\n");
    is_deeply([ @{ ld($u) }{qw(state uncommitted)} ], [ 'none', 1 ],
              'no commits and a file: none, uncommitted');
};

subtest 'load_worktree' => sub {
    my $d = tempdir(CLEANUP => 1);
    my $p = "$d/$REL";
    is_deeply(load_worktree($p, \&parser), [], 'absent: []');
    write_file($p, "ok:x,y\n");
    is_deeply(load_worktree($p, \&parser), [qw(x y)], 'parsed');

    write_file($p, "garbage\n");
    eval { load_worktree($p, \&parser) };
    is($@, "[CWF] ERROR: store.json does not parse; fix or remove it first\n", 'a parse failure dies');

    write_file($p, 'ok:' . ('a' x 1_048_577));
    eval { load_worktree($p, \&parser) };
    is($@, "[CWF] ERROR: store.json cannot be read: oversize\n", 'over the cap dies');

    unlink $p or die "unlink: $!";
    symlink "$d/elsewhere", $p or die "symlink: $!";
    write_file("$d/elsewhere", "ok:a\n");
    eval { load_worktree($p, \&parser) };
    is($@, "[CWF] ERROR: store.json cannot be read: it is a symlink\n", 'a symlink is never followed');
};

done_testing();
